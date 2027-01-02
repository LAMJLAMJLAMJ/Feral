#pragma once

// A room's late tail, as the audio thread runs it: a feedback delay network (FDN) of
// FERAL_ROOM_LINES lines mixed by a Hadamard matrix, each line with a three-band decay filter and a
// slowly wandering length, fed from the room's summed sends through a pre-delay and a chain of
// all-pass diffusers. Every line's output is one of the room's buses, which output taps play.
//
// References for the design (ideas, not code): Jot and Chaigne 1991 (FDN with per-line absorption
// filters), zita-rev1 and the IEM FdnReverb (Hadamard FDNs with modulation).

#include "feral_core.h"

#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <cstring>

namespace feral {

class RoomRuntime {
public:
    static constexpr int N = FERAL_ROOM_LINES;
    static constexpr int kDiffusers = 4;

    explicit RoomRuntime(double sampleRate) : fs(sampleRate) {
        lineSize = powerOfTwo(static_cast<uint32_t>(FERAL_ROOM_MAX_LINE * 1.6 * fs + depthFor(1) + 8));
        preSize = powerOfTwo(static_cast<uint32_t>(FERAL_ROOM_MAX_PREDELAY * fs + FERAL_MAX_FRAMES + 8));
        // Diffuser lengths at 48 kHz: 1.5 to 5.1 ms, mutually prime.
        const int base[kDiffusers] = {73, 109, 179, 241};
        apSize = 0;
        for (int i = 0; i < kDiffusers; ++i) {
            apLen[i] = std::max(1, static_cast<int>(std::lround(base[i] * fs / 48000.0)));
            apSize = std::max(apSize, apLen[i]);
        }
        memory = static_cast<float *>(std::calloc(static_cast<size_t>(N) * lineSize + preSize + kDiffusers * apSize, sizeof(float)));
        clusterSize = powerOfTwo(static_cast<uint32_t>(FERAL_ROOM_MAX_CLUSTER * fs + FERAL_MAX_FRAMES + 8));
        const int cbase[kClusterDiffusers] = {151, 227};
        clusterApSize = 0;
        for (int i = 0; i < kClusterDiffusers; ++i) {
            for (int j = 0; j < N; ++j) {
                clusterApLen[j][i] = std::max(1, static_cast<int>(std::lround(cbase[i] * (1 + 0.07 * j) * fs / 48000.0)));
                clusterApSize = std::max(clusterApSize, clusterApLen[j][i]);
            }
        }
        clusterMemory = static_cast<float *>(std::calloc(
            static_cast<size_t>(N) * clusterSize + static_cast<size_t>(N) * kClusterDiffusers * clusterApSize, sizeof(float)));
    }

    ~RoomRuntime() {
        std::free(memory);
        std::free(clusterMemory);
    }

    RoomRuntime(const RoomRuntime &) = delete;
    RoomRuntime &operator=(const RoomRuntime &) = delete;

    /// Whether the room ran last buffer.
    bool running = false;

    /// Stops the room and empties it; the next process starts it from silence.
    void stop() { running = false; }

    /// Runs one block: x is the room's summed sends (frames samples), out[j] receives line j's
    /// output, and lineIn (null for none) holds each line's own input: sends straight into a line,
    /// with no pre-delay or diffusion (room mics). Audio thread; no allocation.
    ///
    /// A unitary room (p.unitary) is Poletti's multichannel all-pass, w = u - g M s, v = g w + M s,
    /// where s is the lines read back (pure delays in the middle band), M the orthonormal Hadamard
    /// mix and g the feedback gain that gives the middle band's decay over the mean line length.
    void process(const feral_room_params &p, const float *x, float *const *out, int frames,
                 const float *const *lineIn = nullptr) {
        if (!running) start(p);
        updateTargets(p);
        const bool unitary = p.unitary != 0;
        const float inv = 1.0f / static_cast<float>(frames);

        // Line lengths: each glides towards its target, most of the way in about half a second (a
        // new size is heard at once, not over many seconds), never faster than 5 % (so the tail's
        // pitch bends by less than a semitone while it moves), and wanders by the modulation.
        double d0[N], d1[N];
        const double reach = 1.0 - std::exp(-static_cast<double>(frames) / (0.15 * fs));
        const double glide = 0.05 * frames;
        const double depth = depthFor(p.modulation);
        for (int j = 0; j < N; ++j) {
            const double from = length[j];
            const double gap = targetLength[j] - length[j];
            length[j] = std::fabs(gap) < 0.01 ? targetLength[j] : length[j] + std::clamp(gap * reach, -glide, glide);
            const double m0 = depthNow * std::sin(phase[j]);
            phase[j] += 2 * M_PI * rate[j] * frames / fs;
            if (phase[j] > 2 * M_PI) phase[j] -= 2 * M_PI;
            const double m1 = depth * std::sin(phase[j]);
            d0[j] = from + depthNow + m0;
            d1[j] = length[j] + depth + m1;
            // Each line's decay follows its length as it is now, so the decay time is right while the
            // lengths move. A unitary room's lines are pure delays in the middle band (its decay is the
            // feedback gain's) and only shape the other bands relative to it.
            for (int b = 0; b < 3; ++b) {
                const double rate = unitary ? decayRate[b] - decayRate[1] : decayRate[b];
                targetGain[j][b] = static_cast<float>(std::exp(rate * length[j]));
            }
        }
        depthNow = depth;
        double meanLength = 0;
        for (int j = 0; j < N; ++j) meanLength += length[j];
        meanLength /= N;
        targetFeedback = unitary ? static_cast<float>(std::exp(decayRate[1] * meanLength)) : 0.0f;
        // The summed sends into a unitary room hear only its reverberant part, whose energy is
        // N (1 - g²) for an input on every line; scaled to the energy a normal room's tail of the
        // same decay holds (rt / kReferenceDecay of the input's).
        {
            const double g = targetFeedback;
            const double rt = std::clamp<double>(std::isfinite(p.decay[1]) ? p.decay[1] : 2, 0.1, 30);
            targetObjectGain = static_cast<float>(std::sqrt(rt / kReferenceDecay / (N * std::max(1e-6, 1 - g * g))));
        }

        // The decay gains and the input gain move a little towards their targets each block (about
        // 50 ms to settle), so a new decay never clicks.
        const float a = 1.0f - std::exp(-static_cast<float>(frames) / static_cast<float>(0.05 * fs));
        for (int j = 0; j < N; ++j)
            for (int b = 0; b < 3; ++b) gain[j][b] += a * (targetGain[j][b] - gain[j][b]);
        inputGain += a * (targetInputGain - inputGain);
        feedback += a * (targetFeedback - feedback);
        objectGain += a * (targetObjectGain - objectGain);
        diffusion += a * (targetDiffusion - diffusion);
        const float late0 = lateNow, cluster0 = clusterNow;
        const float lateTarget = std::isfinite(p.late) ? std::clamp(p.late, 0.0f, 16.0f) : 1.0f;
        const float clusterTarget = std::isfinite(p.cluster) ? std::clamp(p.cluster, 0.0f, 16.0f) : 0.0f;
        lateNow = lateTarget;
        clusterNow = clusterTarget;
        setCluster(p);
        const bool clusterOn = cluster0 > 0 || clusterTarget > 0;
        const float clusterG = 0.65f * clusterDiffusion;
        const uint32_t cmask = clusterSize - 1;

        // Pre-delay: write the block, then read it back at the pre-delay (crossfading to a new one).
        const uint32_t preMask = preSize - 1;
        float *pre = memory + static_cast<size_t>(N) * lineSize;
        for (int n = 0; n < frames; ++n) pre[(preWrite + static_cast<uint32_t>(n)) & preMask] = x ? x[n] : 0.0f;
        setOnset(p);
        const double target = std::clamp<double>(p.predelay, 0, FERAL_ROOM_MAX_PREDELAY * fs - onsetAt[onsetTaps - 1]);
        if (target - predelay >= 1) {
            // Later: jump there at once, the input rising back from silence over 2 ms. A crossfade
            // would keep playing the shorter pre-delay for a while, and the tail would come early.
            predelay = fromPredelay = target;
            fadeLeft = 0;
            riseLeft = riseLength = std::max(1, static_cast<int>(0.002 * fs));
        } else if (fadeLeft == 0 && predelay - target >= 1) {
            // Earlier: crossfade (the longer read, fading out, is never early).
            fromPredelay = predelay;
            predelay = target;
            fadeLeft = fadeLength = std::max(1, static_cast<int>(0.03 * fs));
        }

        float *ap[kDiffusers];
        for (int i = 0; i < kDiffusers; ++i) ap[i] = memory + static_cast<size_t>(N) * lineSize + preSize + static_cast<size_t>(i) * apSize;
        const float g = 0.7f * diffusion;
        const uint32_t mask = lineSize - 1;

        for (int n = 0; n < frames; ++n) {
            // The input, pre-delayed.
            const uint32_t at = preWrite + static_cast<uint32_t>(n);
            const float t = static_cast<float>(n + 1) * inv;
            const float lateGain = late0 + (lateNow - late0) * t;
            // The cluster hears the pre-delayed input on every line (with the line's sign) and each
            // line's own input, kept for FERAL_ROOM_MAX_CLUSTER.
            {
                const float xc = pre[(at - static_cast<uint32_t>(predelay)) & preMask];
                for (int j = 0; j < N; ++j) {
                    float *h = clusterMemory + static_cast<size_t>(j) * clusterSize;
                    h[clusterWrite & cmask] = (sign(j) ? -xc : xc) + (lineIn && lineIn[j] ? lineIn[j][n] : 0.0f);
                }
            }
            float cl[N] = {};
            if (clusterOn) {
                const float cg = cluster0 + (clusterNow - cluster0) * t;
                for (int j = 0; j < N; ++j) {
                    float c = 0;
                    for (int k = 0; k < kClusterTaps; ++k) {
                        const float *h = clusterMemory + static_cast<size_t>(clusterFrom[j][k]) * clusterSize;
                        c += clusterGain[j][k] * h[(clusterWrite - clusterAt[j][k]) & cmask];
                    }
                    if (clusterG > 0) {
                        for (int i = 0; i < kClusterDiffusers; ++i) {
                            float *ap = clusterMemory + static_cast<size_t>(N) * clusterSize
                                + (static_cast<size_t>(j) * kClusterDiffusers + i) * clusterApSize;
                            int &pos = clusterApPos[j][i];
                            const float d = ap[pos];
                            const float y = d - clusterG * c;
                            ap[pos] = c + clusterG * y;
                            c = y;
                            if (++pos == clusterApLen[j][i]) pos = 0;
                        }
                    }
                    cl[j] = cg * c;
                }
            }
            ++clusterWrite;
            float in = 0;
            for (int k = 0; k < onsetTaps; ++k) in += onsetGain[k] * pre[(at - static_cast<uint32_t>(predelay + onsetAt[k])) & preMask];
            if (fadeLeft > 0) {
                const float w = static_cast<float>(fadeLeft) / static_cast<float>(fadeLength);
                float old = 0;
                for (int k = 0; k < onsetTaps; ++k) old += onsetGain[k] * pre[(at - static_cast<uint32_t>(fromPredelay + onsetAt[k])) & preMask];
                in = in * (1 - w) + old * w;
                --fadeLeft;
            }
            if (riseLeft > 0) {
                in *= 1 - static_cast<float>(riseLeft) / static_cast<float>(riseLength);
                --riseLeft;
            }
            // Diffused by the all-passes.
            for (int i = 0; i < kDiffusers; ++i) {
                float &slot = ap[i][apPos[i]];
                const float d = slot;
                const float y = d - g * in;
                slot = in + g * y;
                in = y;
                if (++apPos[i] == apLen[i]) apPos[i] = 0;
            }
            in *= unitary ? objectGain : inputGain;

            // Read every line, filter it (three-band decay), and send it out.
            float v[N];
            for (int j = 0; j < N; ++j) {
                const double d = d0[j] + (d1[j] - d0[j]) * t;
                // First-order all-pass interpolation (as in Dattorro's plate): lossless, where linear or
                // cubic interpolation would dull the tail a little on every pass. The fraction is kept
                // from 0.5 to 1.5, where the all-pass is well behaved.
                const double whole = std::floor(d - 0.5);
                const auto k = static_cast<uint32_t>(whole);
                const float f = static_cast<float>(d - whole);
                const float c = (1 - f) / (1 + f);
                const float *line = memory + static_cast<size_t>(j) * lineSize;
                const uint32_t i = lineWrite - k;
                const float y = c * (line[i & mask] - interp[j]) + line[(i - 1) & mask];
                interp[j] = y;
                // The three bands from two low-passes (each two one-poles in a row, 12 dB per octave):
                // below the first, between, above the second. With every gain the same this is that
                // gain exactly, whatever the filters do.
                lp1a[j] += c1 * (y - lp1a[j]);
                lp1[j] += c1 * (lp1a[j] - lp1[j]);
                lp2a[j] += c2 * (y - lp2a[j]);
                lp2[j] += c2 * (lp2a[j] - lp2[j]);
                const float s = gain[j][0] * lp1[j] + gain[j][1] * (lp2[j] - lp1[j]) + gain[j][2] * (y - lp2[j]);
                v[j] = s;
                if (!unitary) out[j][n] = filtered(j, lateGain * s + cl[j]);
            }
            // Mix them (a fast Walsh-Hadamard transform, scaled to be lossless) and write them back
            // with the input, which goes into every line with its own sign.
            for (int h = 1; h < N; h <<= 1) {
                for (int i = 0; i < N; i += h << 1) {
                    for (int j = i; j < i + h; ++j) {
                        const float u = v[j], w = v[j + h];
                        v[j] = u + w;
                        v[j + h] = u - w;
                    }
                }
            }
            if (unitary) {
                const float g = feedback;
                for (int j = 0; j < N; ++j) {
                    const float m = v[j] * kScale;
                    const float object = sign(j) ? -in : in;
                    const float u = object + (lineIn && lineIn[j] ? lineIn[j][n] : 0.0f);
                    const float w = u - g * m;
                    float *line = memory + static_cast<size_t>(j) * lineSize;
                    line[lineWrite & mask] = w;
                    // The all-pass's output, less its instantaneous part for the summed sends (they
                    // get the tail only, like a normal room's).
                    out[j][n] = filtered(j, lateGain * (g * (w - object) + m) + cl[j]);
                }
            } else {
                for (int j = 0; j < N; ++j) {
                    float *line = memory + static_cast<size_t>(j) * lineSize;
                    line[lineWrite & mask] = v[j] * kScale + (sign(j) ? -in : in) + (lineIn && lineIn[j] ? lineIn[j][n] : 0.0f);
                }
            }
            ++lineWrite;
        }
        preWrite += static_cast<uint32_t>(frames);
        for (auto &f : hp) f.flush();
        for (auto &f : lo) f.flush();
        for (int j = 0; j < N; ++j) {
            lp1[j] = flush(lp1[j]);
            lp2[j] = flush(lp2[j]);
            lp1a[j] = flush(lp1a[j]);
            lp2a[j] = flush(lp2a[j]);
            interp[j] = flush(interp[j]);
        }
    }

private:
    static constexpr float kScale = 0.25f; // 1 / sqrt(N): makes the Hadamard matrix orthonormal
    static constexpr double kReferenceDecay = 2.0; // seconds: the decay whose tail holds the input's energy

    double fs;
    uint32_t lineSize = 0, preSize = 0;
    int apSize = 0;
    int apLen[kDiffusers] = {};
    int apPos[kDiffusers] = {};
    float *memory = nullptr;
    uint32_t lineWrite = 0, preWrite = 0;

    double length[N] = {}, targetLength[N] = {};
    double rate[N] = {}, phase[N] = {};
    double depthNow = 0;
    float gain[N][3] = {}, targetGain[N][3] = {};
    double decayRate[3] = {}; // ln of the gain per sample of line, per band
    float inputGain = 0, targetInputGain = 0;
    float feedback = 0, targetFeedback = 0;       // a unitary room's feedback gain g
    float objectGain = 0, targetObjectGain = 0;   // a unitary room's gain on the summed sends
    float diffusion = 0, targetDiffusion = 0;
    float lp1[N] = {}, lp2[N] = {}, lp1a[N] = {}, lp2a[N] = {};
    float interp[N] = {}; // each line's all-pass interpolator's last output
    int seed = 0;

    // The cluster: per line, taps of the lines' inputs (clusterFrom) at these ages and gains, then
    // two all-passes.
    static constexpr int kClusterTaps = 8;
    static constexpr int kClusterDiffusers = 2;
    float *clusterMemory = nullptr;
    uint32_t clusterSize = 0, clusterWrite = 0;
    int clusterApSize = 0;
    int clusterApLen[N][kClusterDiffusers] = {};
    int clusterApPos[N][kClusterDiffusers] = {};
    int clusterFrom[N][kClusterTaps] = {};
    uint32_t clusterAt[N][kClusterTaps] = {};
    float clusterGain[N][kClusterTaps] = {};
    float clusterDiffusion = 0;
    float lastSpan = -1;
    int lastClusterSeed = -1;
    float lateNow = 1, clusterNow = 0;

    /// Lays out the cluster's taps over its span (only when it or the seed changed): denser with
    /// time, as a room's reflections are (their count grows with the cube of the time), each louder
    /// the earlier it comes, with its own sign, and per line adding up to the input's energy.
    void setCluster(const feral_room_params &p) {
        clusterDiffusion = std::isfinite(p.cluster_diffusion) ? std::clamp(p.cluster_diffusion, 0.0f, 1.0f) : 0.0f;
        const float span = std::isfinite(p.cluster_span)
            ? std::clamp<float>(p.cluster_span, 16.0f, static_cast<float>(FERAL_ROOM_MAX_CLUSTER * fs)) : static_cast<float>(0.08 * fs);
        if (span == lastSpan && seed == lastClusterSeed) return;
        lastSpan = span;
        lastClusterSeed = seed;
        auto hash = [](double v) { const double x = std::sin(v) * 43758.5453; return x - std::floor(x); };
        for (int j = 0; j < N; ++j) {
            double sum = 0;
            for (int k = 0; k < kClusterTaps; ++k) {
                const double u = hash(12.9898 * (j * kClusterTaps + k + 1) + 78.233 * (seed + 1));
                const double x = (k + u) / kClusterTaps;
                const double at = span * (0.12 + 0.88 * std::cbrt(x));
                clusterAt[j][k] = static_cast<uint32_t>(std::max(1.0, std::round(at)));
                clusterFrom[j][k] = (j + 1 + 5 * k) % N;
                const double g = (span / at) * (hash(3.17 * (j * kClusterTaps + k) + 1.9 * seed + 0.5) < 0.5 ? -1 : 1);
                clusterGain[j][k] = static_cast<float>(g);
                sum += g * g;
            }
            for (int k = 0; k < kClusterTaps; ++k) clusterGain[j][k] = static_cast<float>(clusterGain[j][k] / std::sqrt(sum));
        }
    }

    // Onset: the summed input read at these offsets after the pre-delay, at these gains.
    static constexpr int kOnsetTaps = 8;
    int onsetTaps = 1;
    double onsetAt[kOnsetTaps] = {};
    float onsetGain[kOnsetTaps] = {1};
    float lastOnset = -1;

    void setOnset(const feral_room_params &p) {
        const float o = std::isfinite(p.onset) ? std::clamp<float>(p.onset, 0, static_cast<float>(0.4 * fs)) : 0;
        if (o == lastOnset) return;
        lastOnset = o;
        if (o < 1) {
            onsetTaps = 1;
            onsetAt[0] = 0;
            onsetGain[0] = 1;
            return;
        }
        // Eight taps over the onset, each louder than the last (the level rises linearly), together
        // keeping the input's energy; uneven spacing so they don't make a comb.
        onsetTaps = kOnsetTaps;
        double sum = 0;
        for (int k = 0; k < kOnsetTaps; ++k) {
            const double x = (k + 0.37 * std::sin(2.3 * k + 0.5) * (k > 0 && k < kOnsetTaps - 1)) / (kOnsetTaps - 1);
            onsetAt[k] = std::round(o * x);
            onsetGain[k] = static_cast<float>(k + 1);
            sum += onsetGain[k] * onsetGain[k];
        }
        for (int k = 0; k < kOnsetTaps; ++k) onsetGain[k] = static_cast<float>(onsetGain[k] / std::sqrt(sum));
    }

    // The tail's high-pass and low-pass (two second-order sections per line).
    struct Section {
        float b0 = 1, b1 = 0, b2 = 0, a1 = 0, a2 = 0;
        bool on = false;
    };
    struct State {
        float z1 = 0, z2 = 0;
        void flush() { z1 = RoomRuntime::flush(z1); z2 = RoomRuntime::flush(z2); }
    };
    Section hpSection, loSection;
    State hp[N], lo[N];
    float lastHpf = -1, lastLpf = -1;

    static float run(const Section &c, State &st, float x) {
        const float y = c.b0 * x + st.z1;
        st.z1 = c.b1 * x - c.a1 * y + st.z2;
        st.z2 = c.b2 * x - c.a2 * y;
        return y;
    }

    float filtered(int j, float x) {
        if (hpSection.on) x = run(hpSection, hp[j], x);
        if (loSection.on) x = run(loSection, lo[j], x);
        return x;
    }

    void setFilters(const feral_room_params &p) {
        auto make = [&](float hz, bool high) {
            Section c;
            if (!std::isfinite(hz) || hz <= 0 || hz >= 0.45 * fs) return c;
            const double w = 2 * M_PI * hz / fs, q = M_SQRT1_2;
            const double cw = std::cos(w), alpha = std::sin(w) / (2 * q), a0 = 1 + alpha;
            if (high) {
                c.b0 = static_cast<float>((1 + cw) / 2 / a0); c.b1 = static_cast<float>(-(1 + cw) / a0); c.b2 = c.b0;
            } else {
                c.b0 = static_cast<float>((1 - cw) / 2 / a0); c.b1 = static_cast<float>((1 - cw) / a0); c.b2 = c.b0;
            }
            c.a1 = static_cast<float>(-2 * cw / a0);
            c.a2 = static_cast<float>((1 - alpha) / a0);
            c.on = true;
            return c;
        };
        if (p.hpf != lastHpf) { lastHpf = p.hpf; hpSection = make(p.hpf, true); }
        if (p.lpf != lastLpf) { lastLpf = p.lpf; loSection = make(p.lpf, false); }
    }
    float c1 = 0, c2 = 0;
    double predelay = 0, fromPredelay = 0;
    int fadeLeft = 0, fadeLength = 1;
    int riseLeft = 0, riseLength = 1;
    // The parameters the targets were last worked out from.
    float lastLine = -1, lastDecay[3] = {-1, -1, -1}, lastCross[2] = {-1, -1};

    static uint32_t powerOfTwo(uint32_t n) {
        uint32_t p = 1;
        while (p < n) p <<= 1;
        return p;
    }

    static float flush(float v) { return std::fabs(v) < 1e-20f ? 0.0f : v; }

    /// The lines' wander in samples, at most 0.25 ms.
    double depthFor(float modulation) const { return std::clamp(modulation, 0.0f, 1.0f) * 0.00025 * fs; }

    /// Whether line j takes the input inverted: half the lines, in a pattern no Hadamard row has.
    static bool inputSign(int j) { return (0x6A95u >> j) & 1u; }
    /// With the room's seed: other zones of the same room get other patterns.
    bool sign(int j) const {
        static constexpr uint32_t kPatterns[FERAL_ROOM_ZONES] = {0x6A95u, 0x9C53u, 0x35ACu, 0xC96Au};
        return (kPatterns[static_cast<uint32_t>(seed) % FERAL_ROOM_ZONES] >> j) & 1u;
    }

    static bool isPrime(uint32_t n) {
        if (n < 2) return false;
        for (uint32_t d = 2; d * d <= n; ++d)
            if (n % d == 0) return false;
        return true;
    }

    /// Empties the room and sets everything to the parameters at once.
    void start(const feral_room_params &p) {
        const size_t total = static_cast<size_t>(N) * lineSize + preSize + kDiffusers * static_cast<size_t>(apSize);
        std::memset(memory, 0, total * sizeof(float));
        std::fill(apPos, apPos + kDiffusers, 0);
        std::fill(lp1, lp1 + N, 0.0f);
        std::fill(lp2, lp2 + N, 0.0f);
        std::fill(lp1a, lp1a + N, 0.0f);
        std::fill(lp2a, lp2a + N, 0.0f);
        std::fill(interp, interp + N, 0.0f);
        for (auto &f : hp) f = {};
        for (auto &f : lo) f = {};
        std::memset(clusterMemory, 0, (static_cast<size_t>(N) * clusterSize
                                       + static_cast<size_t>(N) * kClusterDiffusers * clusterApSize) * sizeof(float));
        for (auto &row : clusterApPos) std::fill(row, row + kClusterDiffusers, 0);
        lateNow = std::isfinite(p.late) ? std::clamp(p.late, 0.0f, 16.0f) : 1.0f;
        clusterNow = std::isfinite(p.cluster) ? std::clamp(p.cluster, 0.0f, 16.0f) : 0.0f;
        lastLine = -1;
        lastHpf = lastLpf = -1;
        updateTargets(p);
        for (int j = 0; j < N; ++j) {
            length[j] = targetLength[j];
            for (int b = 0; b < 3; ++b) gain[j][b] = targetGain[j][b];
            rate[j] = 0.09 + 0.071 * j + 0.013 * seed;
            phase[j] = 0.7 * j + 1.3 * seed;
        }
        inputGain = targetInputGain;
        diffusion = targetDiffusion;
        {
            double meanLength = 0;
            for (int j = 0; j < N; ++j) meanLength += length[j];
            meanLength /= N;
            const double g = p.unitary ? std::exp(decayRate[1] * meanLength) : 0.0;
            const double rt = std::clamp<double>(std::isfinite(p.decay[1]) ? p.decay[1] : 2, 0.1, 30);
            feedback = targetFeedback = static_cast<float>(g);
            objectGain = targetObjectGain = static_cast<float>(std::sqrt(rt / kReferenceDecay / (N * std::max(1e-6, 1 - g * g))));
            if (p.unitary)
                for (int j = 0; j < N; ++j)
                    for (int b = 0; b < 3; ++b) gain[j][b] = targetGain[j][b] =
                        static_cast<float>(std::exp((decayRate[b] - decayRate[1]) * length[j]));
        }
        depthNow = depthFor(p.modulation);
        setOnset(p);
        predelay = std::clamp<double>(p.predelay, 0, FERAL_ROOM_MAX_PREDELAY * fs - onsetAt[onsetTaps - 1]);
        fadeLeft = 0;
        riseLeft = 0;
        running = true;
    }

    /// Works out the lines' lengths, decay gains and the input gain from the parameters (only when
    /// they changed: finding the lengths' primes is the costly part).
    void updateTargets(const feral_room_params &p) {
        targetDiffusion = std::isfinite(p.diffusion) ? std::clamp(p.diffusion, 0.0f, 1.0f) : 0.7f;
        bool changed = p.line_length != lastLine || p.seed != seed;
        seed = p.seed;
        setFilters(p);
        for (int b = 0; b < 3; ++b) changed = changed || p.decay[b] != lastDecay[b];
        for (int b = 0; b < 2; ++b) changed = changed || p.crossover[b] != lastCross[b];
        if (!changed) return;
        lastLine = p.line_length;
        std::copy(p.decay, p.decay + 3, lastDecay);
        std::copy(p.crossover, p.crossover + 2, lastCross);

        const double mean = std::clamp<double>(std::isfinite(p.line_length) ? p.line_length : 0.02 * fs,
                                               FERAL_ROOM_MIN_LINE * fs, FERAL_ROOM_MAX_LINE * fs);
        // Lengths from 0.5 to 1.5 times the mean, unevenly spaced, each the nearest prime (so no two
        // lines share a period).
        for (int j = 0; j < N; ++j) {
            const double r = 0.5 + (j + 0.45 * std::sin(1.7 * j + 0.3 + 1.1 * seed)) / (N - 1);
            auto n = static_cast<uint32_t>(std::max(2.0, std::round(mean * r)));
            while (!isPrime(n)) ++n;
            targetLength[j] = n;
        }
        double meanSquare = 0;
        for (int j = 0; j < N; ++j) {
            for (int b = 0; b < 3; ++b) {
                const double rt = std::clamp<double>(std::isfinite(p.decay[b]) ? p.decay[b] : 2, 0.1, 30);
                // RT60: 60 dB down after rt seconds, so each pass of length L loses 60 L / (rt fs) dB.
                targetGain[j][b] = static_cast<float>(std::pow(10.0, -3.0 * targetLength[j] / (rt * fs)));
                decayRate[b] = -3.0 * std::log(10.0) / (rt * fs);
            }
            meanSquare += targetGain[j][1] * targetGain[j][1];
        }
        meanSquare /= N;
        // The tail starts at the same level whatever its decay, as in a real room, where a longer
        // reverberation time means more reverberant sound: a 2 s tail's total energy is about the
        // input's, a 4 s one's twice that. (Each pass keeps g² of it, so the whole tail holds
        // g² / (1 - g²) of what goes in; the input is scaled by the square root of the inverse.)
        // Were the energy kept the same instead, a longer decay would start quieter, and turning
        // the decay up would mostly make the reverb fainter while music plays.
        const double rt = std::clamp<double>(std::isfinite(p.decay[1]) ? p.decay[1] : 2, 0.1, 30);
        targetInputGain = static_cast<float>(std::sqrt(std::max(1e-6, (1 - meanSquare) / meanSquare) * rt / kReferenceDecay) * kScale);
        auto coefficient = [&](float hz, float fallback) {
            const double f = std::clamp<double>(std::isfinite(hz) && hz > 0 ? hz : fallback, 10, 0.45 * fs);
            return static_cast<float>(1 - std::exp(-2 * M_PI * f / fs));
        };
        c1 = coefficient(p.crossover[0], 177);
        c2 = coefficient(p.crossover[1], 5657);
    }
};

}
