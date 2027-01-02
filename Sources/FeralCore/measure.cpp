// Measurements for active acoustics calibration: the measurement object's control-side calls, the
// sweep, the FFT and the deconvolution. The audio thread's part is in core.cpp (renderBlock).

#include "measure.hpp"

#include <algorithm>
#include <cmath>
#include <complex>
#include <vector>

extern "C" {

feral_measure *feral_measure_create(const float *signal, int signal_frames, int record_frames) {
    if (signal_frames < 0 || record_frames <= 0 || record_frames < signal_frames || record_frames > (1 << 26)) return nullptr;
    if (signal_frames > 0 && !signal) return nullptr;
    auto *m = new (std::nothrow) feral_measure;
    if (!m) return nullptr;
    m->signal.assign(signal, signal + signal_frames);
    m->recordFrames = record_frames;
    return m;
}

void feral_measure_destroy(feral_measure *measure) { delete measure; }

int feral_measure_play_output(feral_measure *m, int output) {
    if (!m || output < -1 || output >= FERAL_MAX_CHANNELS) return -1;
    m->playOutput = output;
    return 0;
}

int feral_measure_play_input(feral_measure *m, int input) {
    if (!m || input < -1 || input >= FERAL_MAX_CHANNELS) return -1;
    m->playInput = input;
    return 0;
}

int feral_measure_record(feral_measure *m, int input) {
    if (!m || input < 0 || input >= FERAL_MAX_CHANNELS || m->recordInputs.size() >= FERAL_MAX_CHANNELS) return -1;
    m->recordInputs.push_back(input);
    m->recordings.emplace_back(static_cast<size_t>(m->recordFrames), 0.0f);
    return static_cast<int>(m->recordInputs.size()) - 1;
}

int feral_measure_mute_input(feral_measure *m, int input) {
    if (!m || input < 0 || input >= FERAL_MAX_CHANNELS) return -1;
    m->muted[input] = true;
    return 0;
}

void feral_measure_set_buses(feral_measure *m, float early, float late) {
    if (!m) return;
    m->early = std::isfinite(early) ? std::max(0.0f, early) : 1.0f;
    m->late = std::isfinite(late) ? std::max(0.0f, late) : 1.0f;
}

void feral_measure_set_quiet(feral_measure *m, int quiet) {
    if (m) m->quiet = quiet != 0;
}

int feral_measure_progress(const feral_measure *m) { return m ? m->position.load(std::memory_order_acquire) : 0; }

int feral_measure_done(const feral_measure *m) { return m ? m->done.load(std::memory_order_acquire) : 0; }

int feral_measure_read(const feral_measure *m, int slot, float *out, int frames) {
    if (!m || !out || slot < 0 || slot >= static_cast<int>(m->recordings.size()) || frames < 0) return 0;
    const auto &r = m->recordings[static_cast<size_t>(slot)];
    const int n = std::min(frames, static_cast<int>(r.size()));
    std::copy(r.begin(), r.begin() + n, out);
    return n;
}

void feral_log_sweep(float *out, int frames, double fs, double f0, double f1) {
    if (!out || frames <= 0) return;
    fs = fs > 0 ? fs : 48000;
    f0 = std::clamp(f0, 1.0, 0.49 * fs);
    f1 = std::clamp(f1, f0 * 1.01, 0.49 * fs);
    const double T = frames / fs, k = std::log(f1 / f0);
    // Farina: x(t) = sin(2 pi f0 T / k (e^(t k / T) - 1)), with 10 ms raised-cosine fades.
    const int fade = std::max(1, std::min(frames / 8, static_cast<int>(0.01 * fs)));
    for (int n = 0; n < frames; ++n) {
        const double t = n / fs;
        double v = std::sin(2 * M_PI * f0 * T / k * (std::exp(t * k / T) - 1));
        if (n < fade) v *= 0.5 - 0.5 * std::cos(M_PI * n / fade);
        if (n >= frames - fade) v *= 0.5 - 0.5 * std::cos(M_PI * (frames - 1 - n) / fade);
        out[n] = static_cast<float>(v);
    }
}

int feral_fft(double *re, double *im, int n, int inverse) {
    if (!re || !im || n < 1 || (n & (n - 1)) != 0) return -1;
    // Bit reversal, then iterative radix-2 butterflies.
    for (int i = 1, j = 0; i < n; ++i) {
        int bit = n >> 1;
        for (; j & bit; bit >>= 1) j ^= bit;
        j ^= bit;
        if (i < j) {
            std::swap(re[i], re[j]);
            std::swap(im[i], im[j]);
        }
    }
    for (int len = 2; len <= n; len <<= 1) {
        const double a = (inverse ? 2 : -2) * M_PI / len;
        const double wr = std::cos(a), wi = std::sin(a);
        for (int i = 0; i < n; i += len) {
            double cr = 1, ci = 0;
            for (int j = 0; j < len / 2; ++j) {
                const int u = i + j, v = i + j + len / 2;
                const double tr = re[v] * cr - im[v] * ci, ti = re[v] * ci + im[v] * cr;
                re[v] = re[u] - tr;
                im[v] = im[u] - ti;
                re[u] += tr;
                im[u] += ti;
                const double nr = cr * wr - ci * wi;
                ci = cr * wi + ci * wr;
                cr = nr;
            }
        }
    }
    if (inverse) {
        for (int i = 0; i < n; ++i) {
            re[i] /= n;
            im[i] /= n;
        }
    }
    return 0;
}

int feral_deconvolve(const float *recorded, int recorded_frames, const float *signal, int signal_frames, float *ir,
                     int ir_frames) {
    if (!recorded || !signal || !ir || recorded_frames <= 0 || signal_frames <= 0 || ir_frames <= 0) return -1;
    int n = 1;
    while (n < recorded_frames + signal_frames) n <<= 1;
    std::vector<double> rr(static_cast<size_t>(n), 0), ri(static_cast<size_t>(n), 0), sr(static_cast<size_t>(n), 0),
        si(static_cast<size_t>(n), 0);
    for (int i = 0; i < recorded_frames; ++i) rr[static_cast<size_t>(i)] = recorded[i];
    for (int i = 0; i < signal_frames; ++i) sr[static_cast<size_t>(i)] = signal[i];
    feral_fft(rr.data(), ri.data(), n, 0);
    feral_fft(sr.data(), si.data(), n, 0);
    double peak = 0;
    for (int i = 0; i < n; ++i) peak = std::max(peak, sr[static_cast<size_t>(i)] * sr[static_cast<size_t>(i)] + si[static_cast<size_t>(i)] * si[static_cast<size_t>(i)]);
    // Regularised (Kirkeby): outside the sweep's band |S| is small and the division would blow
    // noise up; eps keeps it 60 dB under the sweep's own level.
    const double eps = 1e-6 * peak;
    for (int i = 0; i < n; ++i) {
        const auto k = static_cast<size_t>(i);
        const std::complex<double> R(rr[k], ri[k]), S(sr[k], si[k]);
        const std::complex<double> H = R * std::conj(S) / (std::norm(S) + eps);
        rr[k] = H.real();
        ri[k] = H.imag();
    }
    feral_fft(rr.data(), ri.data(), n, 1);
    for (int i = 0; i < ir_frames; ++i) ir[i] = i < n ? static_cast<float>(rr[static_cast<size_t>(i)]) : 0.0f;
    return 0;
}

}
