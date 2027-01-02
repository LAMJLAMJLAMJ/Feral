#include "feral_core.h"
#include "render_state.hpp"
#include "binaural.hpp"
#include "reverb.hpp"
#include "measure.hpp"
#include "venue.hpp"

#include <algorithm>
#include <array>
#include <atomic>
#include <chrono>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <mutex>
#include <thread>
#include <vector>

#ifdef __APPLE__
#include <mach/mach.h>
#include <mach/mach_time.h>
#include <mach/thread_policy.h>
#include <os/workgroup.h>
#endif

using feral::RenderState;
using feral::Tap;

feral_state::feral_state(int inputs, int outputs)
    : inputs(inputs), outputs(outputs), taps(outputs), outputParams(outputs, feral_output_defaults()),
      inputParams(inputs, feral_input_defaults()), limiterRelease(outputs, 1.0f), motion(feral_motion_defaults(48000)),
      roomSend(static_cast<size_t>(FERAL_MAX_ROOMS) * inputs, 0.0f),
      roomSendLine(static_cast<size_t>(FERAL_MAX_ROOMS) * inputs, int8_t(-1)),
      roomSendDelay(static_cast<size_t>(FERAL_MAX_ROOMS) * inputs, 0.0f) {
    rooms.fill(feral_room_defaults(48000));
}

bool feral_state::finish(double maxDelay) {
    for (int out = 0; out < outputs; ++out) {
        auto &list = taps[out];
        std::stable_sort(list.begin(), list.end());
        size_t kept = 0;
        for (size_t i = 0; i < list.size(); ++i) {
            if (kept > 0 && list[kept - 1].sameKey(list[i])) {
                if (list[i].kind == FERAL_TAP_DELAY) return false;
                list[kept - 1].gain += list[i].gain;
            } else {
                list[kept++] = list[i];
            }
        }
        list.resize(kept);
        list.erase(std::remove_if(list.begin(), list.end(), [](const Tap &t) { return t.gain == 0.0f; }), list.end());
        for (Tap &t : list) t.delay = static_cast<float>(std::clamp<double>(t.delay, 0, maxDelay));

        feral_output_params &p = outputParams[out];
        p.delay = static_cast<float>(std::clamp<double>(p.delay, 0, maxDelay));
        // The limiter lets go by 20 dB over limiter_release samples.
        limiterRelease[out] = p.limiter_release > 1 ? std::pow(0.1f, 1.0f / p.limiter_release) : 0.0f;
    }
    for (int in = 0; in < inputs; ++in) {
        feral_input_params &p = inputParams[in];
        auto unit = [](float v) { return std::isfinite(v) ? std::clamp(v, 0.0f, 0.999999f) : 0.0f; };
        if (!std::isfinite(p.comp_threshold) || p.comp_threshold < 0) p.comp_threshold = 0;
        if (!std::isfinite(p.comp_ratio) || p.comp_ratio < 1) p.comp_ratio = 1;
        p.comp_attack = unit(p.comp_attack);
        p.comp_release = unit(p.comp_release);
        if (!std::isfinite(p.comp_makeup) || p.comp_makeup < 0) p.comp_makeup = 1;
        if (p.link < 0 || p.link >= inputs || p.link == in) p.link = -1;
        p.delay = std::isfinite(p.delay) ? static_cast<float>(std::clamp<double>(p.delay, 0, maxDelay)) : 0.0f;
        p.trim = std::isfinite(p.trim) ? std::clamp(p.trim, -16.0f, 16.0f) : 1.0f;
        if (!std::isfinite(p.gate_open) || p.gate_open < 0) p.gate_open = 0;
        p.gate_close = std::isfinite(p.gate_close) ? std::clamp(p.gate_close, 0.0f, p.gate_open) : p.gate_open;
        p.gate_floor = std::isfinite(p.gate_floor) ? std::clamp(p.gate_floor, 0.0f, 1.0f) : 0.0f;
        p.gate_ratio = std::isfinite(p.gate_ratio) ? std::clamp(p.gate_ratio, 0.0f, 100.0f) : 0.0f;
        p.gate_attack = std::isfinite(p.gate_attack) && p.gate_attack > 0 ? std::min(p.gate_attack, 1.0f) : 1.0f;
        p.gate_release = unit(p.gate_release);
        p.gate_hold = std::isfinite(p.gate_hold) ? std::clamp(p.gate_hold, 0.0f, 1e7f) : 0.0f;
        for (auto &b : p.bands) {
            if (!std::isfinite(b.threshold) || b.threshold < 0) b.threshold = 0;
            if (!std::isfinite(b.ratio) || b.ratio < 1) b.ratio = 1;
            b.attack = unit(b.attack);
            b.release = unit(b.release);
            if (!std::isfinite(b.gain) || b.gain < 0) b.gain = 1;
        }
    }
    reverb = false;
    for (auto &r : rooms) {
        if (!r.on) continue;
        reverb = true;
        for (float &d : r.decay) d = std::isfinite(d) ? std::clamp(d, 0.1f, 30.0f) : 2.0f;
        if (!std::isfinite(r.predelay) || r.predelay < 0) r.predelay = 0;
        if (!std::isfinite(r.modulation)) r.modulation = 0;
        if (!std::isfinite(r.diffusion)) r.diffusion = 0.7f;
    }
    for (float &g : roomSend) if (!std::isfinite(g)) g = 0;
    for (auto &r : reflections) {
        r.count = std::clamp(r.count, 0, FERAL_MAX_REFLECTIONS);
        if (r.count > 0) reverb = true;
        for (int k = 0; k < r.count; ++k) {
            r.delay[k] = std::isfinite(r.delay[k]) ? static_cast<float>(std::clamp<double>(r.delay[k], 0, maxDelay)) : 0.0f;
            if (!std::isfinite(r.gain[k])) r.gain[k] = 0;
        }
    }
    return true;
}

namespace feral {
namespace {

static_assert(std::atomic<RenderState *>::is_always_lock_free);
static_assert(std::atomic<uint64_t>::is_always_lock_free);
static_assert(std::atomic<float>::is_always_lock_free);

/// Distinct (input, kind) keys one output can have, so the most taps it can ever play at once.
constexpr int kVoicesPerOutput = 2 * FERAL_MAX_CHANNELS + kBuses;

/// A delay that moves: it glides towards its target, or crossfades from an old value to the target.
struct DelayMotion {
    double current = 0;
    double target = 0;
    double from = 0; // the delay being faded out during a crossfade
    int position = 0;
    int length = 0;  // the crossfade's length; 0 when none is running

    void reset(double delay) { current = target = from = delay; position = length = 0; }
};

/// What a delay does over one buffer: the main read moves from d0 to d1, and during a crossfade the
/// old delay's read fades out while the main one fades in (weights w0 to w1 for the main read).
struct DelayPlan {
    double d0, d1;
    bool crossfading;
    double from;
    float w0, w1;
};

/// Raised-cosine crossfade weight for the new read: 0 to 1, and the old read's weight is 1 minus it,
/// so two copies of the same signal sum back to it.
inline float crossfadeShape(double t) {
    if (t >= 1) return 1;
    const double s = std::sin(0.5 * M_PI * t);
    return static_cast<float>(s * s);
}

/// Moves a delay by one buffer. Audio thread.
DelayPlan advance(DelayMotion &m, const feral_motion_params &p, int frames) {
    const double diff = m.target - m.current;
    if (m.length == 0 && diff != 0 && (std::fabs(diff) > p.jump || p.glide_rate <= 0)) {
        // Too far to glide: crossfade to the target.
        m.from = m.current;
        m.current = m.target;
        m.position = 0;
        m.length = std::max(1, static_cast<int>(p.crossfade));
    }
    DelayPlan plan{};
    plan.d0 = m.current;
    // Glide (also during a crossfade, if the target moves on: it then glides from where the new read is).
    const double step = std::max(0.0, static_cast<double>(p.glide_rate)) * frames;
    m.current += std::clamp(m.target - m.current, -step, step);
    plan.d1 = m.current;
    if (m.length > 0) {
        plan.crossfading = true;
        plan.from = m.from;
        plan.w0 = crossfadeShape(static_cast<double>(m.position) / m.length);
        m.position += frames;
        plan.w1 = crossfadeShape(static_cast<double>(m.position) / m.length);
        if (m.position >= m.length) m.length = m.position = 0;
    }
    return plan;
}

/// A delay line: a power-of-two ring the input is written into, one block at a time.
struct DelayLine {
    float *data;
    uint32_t mask;

    void write(uint32_t at, const float *x, int frames) {
        const uint32_t start = at & mask;
        const uint32_t first = std::min<uint32_t>(static_cast<uint32_t>(frames), mask + 1 - start);
        if (x) {
            std::memcpy(data + start, x, first * sizeof(float));
            std::memcpy(data, x + first, (frames - first) * sizeof(float));
        } else {
            std::memset(data + start, 0, first * sizeof(float));
            std::memset(data, 0, (frames - first) * sizeof(float));
        }
    }

    float at(uint32_t i) const { return data[i & mask]; }

    /// x[m - d] for block sample m (the block starts at index `block`), d >= 0. Four-point (cubic)
    /// Lagrange interpolation, exact for whole-sample delays; under one sample, linear, since the
    /// next sample has not arrived yet.
    float read(uint32_t block, int m, double d) const {
        const double whole = std::floor(d);
        const auto k = static_cast<uint32_t>(whole);
        const float f = static_cast<float>(d - whole);
        const uint32_t i = block + static_cast<uint32_t>(m) - k; // x[m - k]
        if (k == 0) return (1 - f) * at(i) + f * at(i - 1);
        const float cm = -f * (f - 1) * (f - 2) / 6, c0 = (f + 1) * (f - 1) * (f - 2) / 2;
        const float c1 = -(f + 1) * f * (f - 2) / 2, c2 = (f + 1) * f * (f - 1) / 6;
        return cm * at(i + 1) + c0 * at(i) + c1 * at(i - 1) + c2 * at(i - 2);
    }

    /// y[m] += g(m) * x[m - d(m)], with the gain going linearly from g0 to g1 and the delay from d0
    /// to d1 over the block (each reaching its end value on the last sample).
    void accumulate(uint32_t block, int frames, double d0, double d1, float g0, float g1, float *__restrict y) const {
        const float gstep = (g1 - g0) / static_cast<float>(frames);
        if (d0 != d1) {
            const double dstep = (d1 - d0) / frames;
            for (int m = 0; m < frames; ++m)
                y[m] += (g0 + gstep * static_cast<float>(m + 1)) * read(block, m, d0 + dstep * (m + 1));
            return;
        }
        // A fixed delay: the interpolation weights are the same for the whole block.
        const double whole = std::floor(d0);
        const auto k = static_cast<uint32_t>(whole);
        const float f = static_cast<float>(d0 - whole);
        const uint32_t oldest = (block - k - 2) & mask; // the earliest sample any output needs
        if (k == 0 || oldest + static_cast<uint32_t>(frames) + 3 > mask + 1) {
            for (int m = 0; m < frames; ++m) y[m] += (g0 + gstep * static_cast<float>(m + 1)) * read(block, m, d0);
            return;
        }
        const float *__restrict x = data + oldest + 2; // x[m] here is the input k samples before block sample m
        if (f == 0) {
            if (g0 == g1) for (int m = 0; m < frames; ++m) y[m] += g1 * x[m];
            else for (int m = 0; m < frames; ++m) y[m] += (g0 + gstep * static_cast<float>(m + 1)) * x[m];
            return;
        }
        const float cm = -f * (f - 1) * (f - 2) / 6, c0 = (f + 1) * (f - 1) * (f - 2) / 2;
        const float c1 = -(f + 1) * f * (f - 2) / 2, c2 = (f + 1) * f * (f - 1) / 6;
        if (g0 == g1) {
            const float a = g1 * cm, b = g1 * c0, c = g1 * c1, d = g1 * c2;
            for (int m = 0; m < frames; ++m) y[m] += a * x[m + 1] + b * x[m] + c * x[m - 1] + d * x[m - 2];
            return;
        }
        for (int m = 0; m < frames; ++m) {
            const float v = cm * x[m + 1] + c0 * x[m] + c1 * x[m - 1] + c2 * x[m - 2];
            y[m] += (g0 + gstep * static_cast<float>(m + 1)) * v;
        }
    }

    /// Plays a moving delay for one block: one read, or two during a crossfade. The gain and the
    /// crossfade weight both ramp over the block; their product is ramped between its end values.
    void accumulate(uint32_t block, int frames, const DelayPlan &plan, float g0, float g1, float *y) const {
        if (!plan.crossfading) {
            accumulate(block, frames, plan.d0, plan.d1, g0, g1, y);
            return;
        }
        accumulate(block, frames, plan.from, plan.from, g0 * (1 - plan.w0), g1 * (1 - plan.w1), y);
        accumulate(block, frames, plan.d0, plan.d1, g0 * plan.w0, g1 * plan.w1, y);
    }
};

/// A tap as the audio thread plays it: where its gain and delay are now, and where they are going.
struct Voice {
    int32_t input;
    int32_t kind;
    float gain;      // now
    float target;    // where it is going
    int32_t fadeLeft; // samples left of a long fade; 0 means it reaches the target this buffer
    bool live;       // in the current state (otherwise it is fading out)
    DelayMotion delay;

    bool before(const Tap &t) const { return input != t.input ? input < t.input : kind < t.kind; }
    bool sameKey(const Tap &t) const { return input == t.input && kind == t.kind; }

    /// This buffer's gain ramp.
    void advanceGain(int frames, float &g0, float &g1) {
        g0 = gain;
        if (fadeLeft > frames) {
            gain += (target - gain) * static_cast<float>(frames) / static_cast<float>(fadeLeft);
            fadeLeft -= frames;
        } else {
            gain = target;
            fadeLeft = 0;
        }
        g1 = gain;
    }
};

/// One output's processing, as the audio thread runs it.
struct OutputRuntime {
    bool started = false; // false until the first buffer, which takes the targets as they are
    DelayMotion delay;
    feral_biquad eq[FERAL_EQ_BANDS];
    float z1[FERAL_EQ_BANDS], z2[FERAL_EQ_BANDS];
    float gain = 1;
    float mute = 1;       // 1 playing, 0 muted
    float envelope = 0;   // the limiter's peak follower
};

/// One input's EQ and compressor, as the audio thread runs them. Everything starts at rest: a flat
/// EQ (so a new EQ ramps in over a buffer), the follower at silence, unity makeup.
struct InputRuntime {
    feral_biquad eq[FERAL_INPUT_EQ_BANDS];
    float z1[FERAL_INPUT_EQ_BANDS], z2[FERAL_INPUT_EQ_BANDS];
    float envelope = 0;
    float makeup = 1;
    DelayMotion delay;
    float trim = 1;
    // Multiband: the crossover's sections now and their state, each band's follower and gain.
    bool split = false;
    feral_biquad crossover[FERAL_CROSSOVER_SECTIONS];
    float xz1[FERAL_CROSSOVER_SECTIONS], xz2[FERAL_CROSSOVER_SECTIONS];
    float bandEnvelope[FERAL_COMP_BANDS] = {};
    float bandGain[FERAL_COMP_BANDS] = {1, 1, 1};
    // The gate: its key filter and its state, the key's level, whether it is open, the hold left
    // and the gain now. It starts open, at unity.
    feral_biquad key[FERAL_GATE_KEY_SECTIONS];
    float kz1[FERAL_GATE_KEY_SECTIONS] = {}, kz2[FERAL_GATE_KEY_SECTIONS] = {};
    float gateLevel = 0;
    bool gateOpen = true;
    float gateHold = 0;
    float gateGain = 1;
    // A mic's two buses: each EQ's sections now and their state, and each gain now.
    feral_biquad earlyEQ[FERAL_BUS_EQ_BANDS], lateEQ[FERAL_BUS_EQ_BANDS];
    float ez1[FERAL_BUS_EQ_BANDS] = {}, ez2[FERAL_BUS_EQ_BANDS] = {};
    float lz1[FERAL_BUS_EQ_BANDS] = {}, lz2[FERAL_BUS_EQ_BANDS] = {};
    float earlyGain = 1, lateGain = 1;
    // A dual-band input's crossover sections now, their state and the band gains now.
    feral_biquad dual[FERAL_DUAL_SECTIONS];
    float dz1[FERAL_DUAL_SECTIONS] = {}, dz2[FERAL_DUAL_SECTIONS] = {};
    float dualLow = 1, dualHigh = 1;
    bool dualOn = false;

    InputRuntime() {
        for (auto &b : dual) b = {1, 0, 0, 0, 0};
        for (auto &b : earlyEQ) b = {1, 0, 0, 0, 0};
        for (auto &b : lateEQ) b = {1, 0, 0, 0, 0};
        for (auto &b : key) b = {1, 0, 0, 0, 0};
        for (auto &b : crossover) b = {1, 0, 0, 0, 0};
        std::fill(xz1, xz1 + FERAL_CROSSOVER_SECTIONS, 0.0f);
        std::fill(xz2, xz2 + FERAL_CROSSOVER_SECTIONS, 0.0f);
        for (auto &b : eq) b = {1, 0, 0, 0, 0};
        std::fill(z1, z1 + FERAL_INPUT_EQ_BANDS, 0.0f);
        std::fill(z2, z2 + FERAL_INPUT_EQ_BANDS, 0.0f);
    }
};

constexpr feral_biquad kFlat = {1, 0, 0, 0, 0};

/// One early reflection as the audio thread plays it: its gain (ramping) and its delay (moving).
struct ReflectionVoice {
    float gain;
    float target;
    int32_t fadeLeft;
    DelayMotion delay;
};

/// An input's wall filter, now (it moves to the state's over a buffer) and its sections' state.
struct ReflectionFilter {
    feral_biquad now[FERAL_REFLECTION_FILTER];
    float z1[FERAL_REFLECTION_FILTER], z2[FERAL_REFLECTION_FILTER];
    bool started;
};

inline bool isFlat(const feral_biquad &b) {
    return b.b0 == 1 && b.b1 == 0 && b.b2 == 0 && b.a1 == 0 && b.a2 == 0;
}

inline bool operator!=(const feral_biquad &a, const feral_biquad &b) {
    return a.b0 != b.b0 || a.b1 != b.b1 || a.b2 != b.b2 || a.a1 != b.a1 || a.a2 != b.a2;
}

inline float flushTiny(float v) { return std::fabs(v) < 1e-20f ? 0.0f : v; }

}
}

using namespace feral;

/// The per-output work of one block, as the audio thread hands it to the workers.
struct RenderJob {
    /// kPhaseReverb: rooms and reflections (chunks are rooms, then inputs); kPhaseOutputs: outputs.
    int phase = 1;
    float *const *outputs = nullptr;
    int frames = 0;
    uint32_t block = 0;
    int lines = 0;
    const RenderState *next = nullptr;
    const feral_motion_params *motion = nullptr;
    int rendered = 0;
};

/// Render workers. Each block the audio thread writes the job, then publishes a ticket holding the
/// number of chunks (of kChunkOutputs outputs each) and wakes the workers; everyone, the audio
/// thread too, takes chunk numbers from the ticket until none are left, and the audio thread waits
/// for the chunks already taken. A ticket taken from an earlier block holds a number past its own
/// chunk count, so a late worker does nothing.
constexpr int kPhaseReverb = 0, kPhaseOutputs = 1;

struct WorkerPool {
    static constexpr int kChunkOutputs = 4;
    /// Inputs per chunk of the reverb phase.
    static constexpr int kChunkInputs = 8;
    std::vector<std::thread> threads;
    std::atomic<uint32_t> generation{0};
    std::atomic<bool> quit{false};
    std::atomic<uint64_t> ticket{0}; // chunk count << 32 | next chunk
    std::atomic<int> chunksDone{0};
    std::atomic<uint32_t> active{0};
    RenderJob job;
#ifdef __APPLE__
    std::mutex workgroupMutex;
    std::vector<os_workgroup_t> retained; // every workgroup ever set, released on destroy
    std::atomic<os_workgroup_t> workgroup{nullptr};
    std::atomic<uint32_t> workgroupSeq{0};
#endif
};

struct feral_core {
    double sampleRate;
    double maxDelay;
    WorkerPool *pool = nullptr;

    // Shared between the threads. The control thread stores a new state into latest; the audio
    // thread loads it at the start of each buffer and, once it has switched, stores the state's
    // sequence into acknowledged. States are published in sequence order and the audio thread only
    // moves forward, so any state older than the acknowledged one will never be read again.
    std::atomic<RenderState *> latest{nullptr};
    std::atomic<uint64_t> acknowledged{0};

    // Audio thread only (and the control thread while the audio thread is detached).
    RenderState *current = nullptr;
    // calloc'd: untouched pages cost nothing, and most outputs use only a few of their voices.
    Voice *voices = static_cast<Voice *>(std::calloc(static_cast<size_t>(FERAL_MAX_CHANNELS) * kVoicesPerOutput, sizeof(Voice)));
    std::vector<int> voiceCount = std::vector<int>(FERAL_MAX_CHANNELS, 0);
    std::vector<Voice> mergeScratch = std::vector<Voice>(kVoicesPerOutput);
    int voiceOutputs = 0; // outputs below this may have voices
    std::vector<OutputRuntime> outputRuntime = std::vector<OutputRuntime>(FERAL_MAX_CHANNELS);
    std::vector<InputRuntime> inputRuntime = std::vector<InputRuntime>(FERAL_MAX_CHANNELS);
    // Processed inputs, one block each. Untouched pages cost nothing, so unprocessed inputs are free.
    float *inputScratch = nullptr;
    const float *inputSources[FERAL_MAX_CHANNELS] = {};
    // What each input's room sends carry: a mic's Late bus (in lateScratch), or inputSources.
    float *lateScratch = nullptr;
    const float *lateSources[FERAL_MAX_CHANNELS] = {};
    // The measurement: the control side stores one into measureLatest; the audio thread stores the
    // one it holds into measureHeld at the start of each buffer (see feral_core_stop_measure).
    std::atomic<feral_measure *> measureLatest{nullptr};
    std::atomic<feral_measure *> measureHeld{nullptr};
    float measureEarly = 1, measureLate = 1; // this buffer's bus scales (audio thread)
    std::atomic<bool> inBlock{false};         // set while renderBlock runs
    std::atomic<uint64_t> blocksDone{0};      // renderBlock calls finished
    const float *rawInputs[FERAL_MAX_CHANNELS] = {};
    // Linked inputs' bands while their multiband compressors run: [member][band], one block each.
    std::vector<float> bandScratch = std::vector<float>(static_cast<size_t>(FERAL_LINK_MAX * FERAL_COMP_BANDS) * FERAL_MAX_FRAMES);
    float *lineMemory = nullptr;
    uint32_t lineMask = 0;
    uint32_t writeIndex = 0;   // where the next block goes in every delay line
    int inputLinesUsed = 0;    // input delay lines written since the last clear
    int preLinesUsed = 0;      // the same for inputs' own delay lines
    int outputLinesUsed = 0;
    const float *inputPointers[FERAL_MAX_CHANNELS] = {};
    float *outputPointers[FERAL_MAX_CHANNELS] = {};

    // Control side only. The mutex orders publish and collect if they run on different threads;
    // the audio thread never takes it.
    std::mutex controlMutex;
    uint64_t nextSequence = 1;
    std::vector<RenderState *> published; // oldest first, the newest last
    std::atomic<size_t> liveStates{0};

    // The test signal. The control side sets the targets; the generator's state is the audio thread's.
    std::atomic<int> testKind{FERAL_TEST_OFF};
    std::atomic<float> testGain{0};
    std::atomic<float> testHz{1000};
    std::vector<float> testBuffer = std::vector<float>(FERAL_TEST_MAX_FRAMES);
    float testLastGain = 0;
    uint32_t testRandom = 0x9E3779B9u;
    float pink[7] = {};
    double testPhase = 0;

    // Counters written by the audio thread.
    std::atomic<uint64_t> buffers{0};
    std::atomic<uint64_t> lateBuffers{0};
    std::atomic<uint64_t> stateSwaps{0};
    std::atomic<float> maxLoad{0};
    std::atomic<uint32_t> activeTaps{0};

    // Level meters. The audio thread writes them; one other thread reads them (feral_core_read_meters).
    // Peaks are linear and start again from 0 when read; powers are mean squares averaged over about
    // 300 ms. The *State arrays are the audio thread's own copies of the averages.
    std::array<std::atomic<float>, FERAL_MAX_CHANNELS> inputPeak{}, inputPower{}, outputPeak{}, outputPower{};
    std::array<float, FERAL_MAX_CHANNELS> inputPowerState{}, outputPowerState{};
    // Each input compressor's deepest reduction in dB since the last read.
    std::array<std::atomic<float>, FERAL_MAX_CHANNELS> inputReduction{};
    std::array<std::atomic<float>, FERAL_MAX_CHANNELS> gateReduction{};
    std::array<std::atomic<float>, static_cast<size_t>(FERAL_MAX_CHANNELS) * FERAL_COMP_BANDS> bandReduction{};

    // The analysis tap: one input's samples before and after its processing, in rings the audio
    // thread writes and one other thread reads (feral_core_read_analysis).
    std::atomic<int> analysisInput{-1};
    int analysisLast = -1; // audio thread: the input the rings hold
    std::atomic<uint64_t> analysisWritten{0};
    std::array<std::atomic<float>, FERAL_ANALYSIS_FRAMES> analysisPre{}, analysisPost{};
    // The timecode tap: one input's raw samples, for LTC (feral_core_read_timecode).
    std::atomic<int> timecodeInput{-1};
    std::atomic<uint64_t> timecodeWritten{0};
    std::array<std::atomic<float>, FERAL_TIMECODE_FRAMES> timecodeRing{};
    int meteredInputs = 0, meteredOutputs = 0;

    // The monitor, handed over like the render states: the control side stores the newest into
    // monitorLatest, the audio thread stores the sequence of the one it uses into monitorAcknowledged,
    // and feral_core_collect frees the older ones. The convolver is made with the first monitor.
    std::atomic<feral_monitor *> monitorLatest{nullptr};
    std::atomic<uint64_t> monitorAcknowledged{0};
    std::vector<feral_monitor *> monitors; // control side, oldest first
    uint64_t nextMonitor = 1;
    feral::BinauralRuntime *binaural = nullptr;
    uint64_t monitorSeen = 0;      // audio thread
    bool binauralRunning = false;  // audio thread: false after the monitor was off or on PFL
    const float *monitorSignals[FERAL_MAX_CHANNELS] = {};
    // What the monitor hears from each input.
    std::array<std::atomic<uint8_t>, FERAL_MAX_CHANNELS> solo{};
    std::array<std::atomic<float>, FERAL_MAX_CHANNELS> pflLeft{}, pflRight{};

    DelayLine inputLine(int in) { return {lineMemory + static_cast<size_t>(in) * (lineMask + 1), lineMask}; }
    DelayLine preLine(int in) {
        return {lineMemory + static_cast<size_t>(2 * FERAL_MAX_CHANNELS + in) * (lineMask + 1), lineMask};
    }
    DelayLine outputLine(int out) {
        return {lineMemory + static_cast<size_t>(FERAL_MAX_CHANNELS + out) * (lineMask + 1), lineMask};
    }
    Voice *outputVoices(int out) { return voices + static_cast<size_t>(out) * kVoicesPerOutput; }

    // The reverb (rooms and early reflections). Audio thread only, like the voices.
    feral::RoomRuntime *rooms[FERAL_MAX_ROOMS] = {};
    float roomSendNow[FERAL_MAX_ROOMS][FERAL_MAX_CHANNELS] = {};
    double roomDelayNow[FERAL_MAX_ROOMS][FERAL_MAX_CHANNELS] = {}; // each send's delay as it glides
    float *roomInput = nullptr;     // FERAL_MAX_ROOMS blocks
    float *roomLineInput = nullptr; // FERAL_MAX_ROOMS * FERAL_ROOM_LINES blocks: sends straight into a line
    ReflectionVoice *reflectionVoices = nullptr; // FERAL_MAX_CHANNELS * FERAL_MAX_REFLECTIONS
    ReflectionFilter reflectionFilter[FERAL_MAX_CHANNELS];
    float *reflectionLines = nullptr; // each input's wall-filtered delay line
    float *reflectionScratch = nullptr; // one block per input
    int reflectionLinesUsed = 0;
    float *busScratch = nullptr;    // kBuses blocks, `frames` apart
    const float *busSignals[kBuses] = {};
    int busesSet = 0;               // busSignals below this may be non-null
    bool reverbRunning = false;     // anything still sounding from the reverb
    // Per input, how many more samples of silence its reflection line needs before it holds none
    // of an earlier signal (so a reflection that starts later never plays stale samples).
    int reflectionDirty[FERAL_MAX_CHANNELS] = {};
    std::atomic<int> reverbAlive{0}; // chunks of this block's reverb phase that left something sounding
    // The solo's own rooms: while any input is soloed (and a monitor is set), each room runs a second
    // time on the soloed inputs' sends alone, so the monitor hears the solo with its own tail.
    feral::RoomRuntime *soloRooms[FERAL_MAX_ROOMS] = {};
    float *soloRoomInput = nullptr;  // FERAL_MAX_ROOMS blocks
    float *soloBusScratch = nullptr; // kRoomBuses blocks, `frames` apart
    const float *soloBusSignals[kRoomBuses] = {};
    bool soloBusesSet = false;       // soloBusSignals hold this block's solo tails
    // This block's solo, read once so the reverb phase and the monitor agree.
    bool soloNow[FERAL_MAX_CHANNELS] = {};
    bool soloAny = false;

    DelayLine reflectionLine(int in) { return {reflectionLines + static_cast<size_t>(in) * (lineMask + 1), lineMask}; }

    // The virtual venue, handed over like the monitor. Its history: every output after its
    // processing and every raw input, in rings indexed by venueClock (samples since the core was
    // made); samples older than venueStart were never written for this run and read as silence.
    std::atomic<feral_venue *> venueLatest{nullptr};
    std::atomic<uint64_t> venueAcknowledged{0};
    std::atomic<int> venueMics{0};
    std::vector<feral_venue *> venues; // control side, oldest first
    uint64_t nextVenue = 1;
    feral_venue *venue = nullptr;      // audio thread: the one playing (null or no mics: off)
    float *venueOutputs = nullptr;     // FERAL_MAX_CHANNELS rings
    float *venueInputs = nullptr;      // FERAL_MAX_CHANNELS rings
    uint32_t venueMask = 0;
    uint64_t venueClock = 0;
    uint64_t venueStart = 0;
    bool venueRunning = false;
    feral::RoomRuntime *venueRoom = nullptr;
    float *venueRoomIn = nullptr;      // one block
    float *venueRoomLines = nullptr;   // FERAL_ROOM_LINES blocks
    float *venueMicSignals = nullptr;  // FERAL_VENUE_MAX_MICS blocks
    const float *venueReplace[FERAL_MAX_CHANNELS] = {}; // this block's mic signal per input, or null

    float *venueOutputRing(int out) { return venueOutputs + static_cast<size_t>(out) * (venueMask + 1); }
    float *venueInputRing(int in) { return venueInputs + static_cast<size_t>(in) * (venueMask + 1); }
};

namespace {
void workerMain(feral_core *core);
}

extern "C" {

feral_motion_params feral_motion_defaults(double sample_rate) {
    return {0.005f, static_cast<float>(0.005 * sample_rate), static_cast<float>(0.030 * sample_rate)};
}

feral_output_params feral_output_defaults(void) {
    feral_output_params p{};
    p.delay = 0;
    for (auto &b : p.eq) b = kFlat;
    p.gain = 1;
    p.limiter_threshold = 0;
    p.limiter_release = 9600; // 200 ms at 48 kHz
    p.mute = 0;
    return p;
}

feral_input_params feral_input_defaults(void) {
    feral_input_params p{};
    for (auto &b : p.eq) b = kFlat;
    p.comp_threshold = 0;
    p.comp_ratio = 1;
    p.comp_attack = 0;
    p.comp_release = 0;
    p.comp_makeup = 1;
    p.delay = 0;
    p.trim = 1;
    p.gate_open = 0;
    p.gate_close = 0;
    p.gate_floor = 0;
    p.gate_ratio = 0;
    p.gate_attack = 1;
    p.gate_release = 0;
    p.gate_hold = 0;
    for (auto &b : p.gate_key) b = kFlat;
    p.multiband = 0;
    for (auto &b : p.crossover) b = kFlat;
    for (auto &b : p.bands) b = {0, 1, 0, 0, 1};
    p.link = -1;
    p.buses = 0;
    p.early_gain = 1;
    p.late_gain = 1;
    for (auto &b : p.early_eq) b = kFlat;
    for (auto &b : p.late_eq) b = kFlat;
    p.dual_band = 0;
    p.dual_low = 1;
    p.dual_high = 1;
    for (auto &b : p.dual_split) b = kFlat;
    return p;
}

feral_core *feral_core_create(double sample_rate) {
    auto *core = new feral_core;
    core->sampleRate = sample_rate > 0 ? sample_rate : 48000;
    core->maxDelay = std::floor(FERAL_MAX_DELAY_SECONDS * core->sampleRate);
    uint32_t length = 1;
    while (length < core->maxDelay + FERAL_MAX_FRAMES + 8) length <<= 1;
    core->lineMask = length - 1;
    // Untouched pages of calloc'd memory cost nothing, so lines for unused channels are free.
    // Input delay lines (taps read them), output alignment lines, and the lines for inputs' own delay.
    core->lineMemory = static_cast<float *>(std::calloc(static_cast<size_t>(3 * FERAL_MAX_CHANNELS) * length, sizeof(float)));
    core->inputScratch = static_cast<float *>(std::calloc(static_cast<size_t>(FERAL_MAX_CHANNELS) * FERAL_MAX_FRAMES, sizeof(float)));
    core->lateScratch = static_cast<float *>(std::calloc(static_cast<size_t>(FERAL_MAX_CHANNELS) * FERAL_MAX_FRAMES, sizeof(float)));
    for (auto &room : core->rooms) room = new feral::RoomRuntime(core->sampleRate);
    for (auto &room : core->soloRooms) room = new feral::RoomRuntime(core->sampleRate);
    core->soloRoomInput = static_cast<float *>(std::calloc(static_cast<size_t>(FERAL_MAX_ROOMS) * FERAL_MAX_FRAMES, sizeof(float)));
    core->soloBusScratch = static_cast<float *>(std::calloc(static_cast<size_t>(kRoomBuses) * FERAL_MAX_FRAMES, sizeof(float)));
    core->roomInput = static_cast<float *>(std::calloc(static_cast<size_t>(FERAL_MAX_ROOMS) * FERAL_MAX_FRAMES, sizeof(float)));
    core->roomLineInput = static_cast<float *>(
        std::calloc(static_cast<size_t>(FERAL_MAX_ROOMS) * FERAL_ROOM_LINES * FERAL_MAX_FRAMES, sizeof(float)));
    core->reflectionVoices = static_cast<ReflectionVoice *>(
        std::calloc(static_cast<size_t>(FERAL_MAX_CHANNELS) * FERAL_MAX_REFLECTIONS, sizeof(ReflectionVoice)));
    core->reflectionLines = static_cast<float *>(std::calloc(static_cast<size_t>(FERAL_MAX_CHANNELS) * length, sizeof(float)));
    core->reflectionScratch = static_cast<float *>(std::calloc(static_cast<size_t>(FERAL_MAX_CHANNELS) * FERAL_MAX_FRAMES, sizeof(float)));
    core->busScratch = static_cast<float *>(std::calloc(static_cast<size_t>(kBuses) * FERAL_MAX_FRAMES, sizeof(float)));
    for (auto &f : core->reflectionFilter) f = ReflectionFilter{{kFlat, kFlat}, {}, {}, false};
    uint32_t venueLength = 1;
    while (venueLength < FERAL_VENUE_MAX_DELAY * core->sampleRate + 2 * FERAL_MAX_FRAMES + 8) venueLength <<= 1;
    core->venueMask = venueLength - 1;
    core->venueOutputs = static_cast<float *>(std::calloc(static_cast<size_t>(FERAL_MAX_CHANNELS) * venueLength, sizeof(float)));
    core->venueInputs = static_cast<float *>(std::calloc(static_cast<size_t>(FERAL_MAX_CHANNELS) * venueLength, sizeof(float)));
    core->venueRoom = new feral::RoomRuntime(core->sampleRate);
    core->venueRoomIn = static_cast<float *>(std::calloc(FERAL_MAX_FRAMES, sizeof(float)));
    core->venueRoomLines = static_cast<float *>(std::calloc(static_cast<size_t>(FERAL_ROOM_LINES) * FERAL_MAX_FRAMES, sizeof(float)));
    core->venueMicSignals = static_cast<float *>(std::calloc(static_cast<size_t>(FERAL_VENUE_MAX_MICS) * FERAL_MAX_FRAMES, sizeof(float)));
    return core;
}

int feral_core_start_workers(feral_core *core, int count) {
    if (core->pool || count <= 0) return feral_core_workers(core);
    core->pool = new WorkerPool;
    const int n = std::min(count, FERAL_MAX_WORKERS);
    for (int i = 0; i < n; ++i) core->pool->threads.emplace_back(workerMain, core);
    return n;
}

int feral_core_workers(const feral_core *core) { return core->pool ? static_cast<int>(core->pool->threads.size()) : 0; }

void feral_core_set_workgroup(feral_core *core, void *workgroup) {
#ifdef __APPLE__
    if (!core->pool) return;
    WorkerPool &p = *core->pool;
    std::lock_guard<std::mutex> lock(p.workgroupMutex);
    auto wg = static_cast<os_workgroup_t>(workgroup);
    if (wg) {
        os_retain(wg);
        p.retained.push_back(wg);
    }
    p.workgroup.store(wg, std::memory_order_release);
    p.workgroupSeq.fetch_add(1, std::memory_order_acq_rel);
    // Wake the workers so they join it before the next block.
    p.generation.fetch_add(1, std::memory_order_release);
    p.generation.notify_all();
#else
    (void)core;
    (void)workgroup;
#endif
}

void feral_core_destroy(feral_core *core) {
    if (!core) return;
    if (WorkerPool *p = core->pool) {
        p->quit.store(true, std::memory_order_release);
        p->generation.fetch_add(1, std::memory_order_release);
        p->generation.notify_all();
        for (std::thread &t : p->threads) t.join();
#ifdef __APPLE__
        for (os_workgroup_t wg : p->retained) os_release(wg);
#endif
        delete p;
    }
    for (RenderState *s : core->published) delete s;
    for (feral_monitor *m : core->monitors) delete m;
    delete core->binaural;
    for (feral_venue *v : core->venues) delete v;
    std::free(core->venueOutputs);
    std::free(core->venueInputs);
    delete core->venueRoom;
    std::free(core->venueRoomIn);
    std::free(core->venueRoomLines);
    std::free(core->venueMicSignals);
    std::free(core->lineMemory);
    std::free(core->inputScratch);
    std::free(core->lateScratch);
    for (auto *room : core->rooms) delete room;
    for (auto *room : core->soloRooms) delete room;
    std::free(core->soloRoomInput);
    std::free(core->soloBusScratch);
    std::free(core->roomInput);
    std::free(core->roomLineInput);
    std::free(core->reflectionVoices);
    std::free(core->reflectionLines);
    std::free(core->reflectionScratch);
    std::free(core->busScratch);
    std::free(core->voices);
    delete core;
}

double feral_core_max_delay(const feral_core *core) { return core->maxDelay; }

feral_state *feral_state_create(int inputs, int outputs) {
    if (inputs < 0 || outputs < 0 || inputs > FERAL_MAX_CHANNELS || outputs > FERAL_MAX_CHANNELS) return nullptr;
    return new feral_state(inputs, outputs);
}

void feral_state_destroy(feral_state *state) { delete state; }

int feral_state_add_gain(feral_state *state, int input, int output, float gain) {
    if (input < 0 || input >= state->inputs || output < 0 || output >= state->outputs) return -1;
    state->taps[output].push_back({input, FERAL_TAP_GAIN, gain, 0});
    return 0;
}

int feral_state_add_delay(feral_state *state, int input, int output, float gain, float delay) {
    if (input < 0 || input >= state->inputs || output < 0 || output >= state->outputs) return -1;
    state->taps[output].push_back({input, FERAL_TAP_DELAY, gain, std::isfinite(delay) ? delay : 0});
    return 0;
}

int feral_state_set_output(feral_state *state, int output, const feral_output_params *params) {
    if (output < 0 || output >= state->outputs) return -1;
    state->outputParams[output] = *params;
    return 0;
}

void feral_state_set_motion(feral_state *state, const feral_motion_params *motion) { state->motion = *motion; }

int feral_state_set_input(feral_state *state, int input, const feral_input_params *params) {
    if (input < 0 || input >= state->inputs) return -1;
    state->inputParams[input] = *params;
    return 0;
}

feral_room_params feral_room_defaults(double sample_rate) {
    feral_room_params p{};
    p.on = 0;
    p.decay[0] = p.decay[1] = p.decay[2] = 2;
    p.crossover[0] = 177;
    p.crossover[1] = 5657;
    p.predelay = 0;
    p.line_length = static_cast<float>(0.02 * (sample_rate > 0 ? sample_rate : 48000));
    p.diffusion = 0.7f;
    p.modulation = 0.5f;
    p.unitary = 0;
    p.onset = 0;
    p.hpf = 0;
    p.lpf = 0;
    p.seed = 0;
    p.late = 1;
    p.cluster = 0;
    p.cluster_span = static_cast<float>(0.08 * (sample_rate > 0 ? sample_rate : 48000));
    p.cluster_diffusion = 0;
    return p;
}

int feral_state_set_room_send_delay(feral_state *state, int input, int room, float samples) {
    if (input < 0 || input >= state->inputs || room < 0 || room >= FERAL_MAX_ROOMS) return -1;
    state->roomSendDelay[static_cast<size_t>(room) * state->inputs + input] = std::isfinite(samples) ? std::max(0.0f, samples) : 0.0f;
    return 0;
}

int feral_state_set_room(feral_state *state, int room, const feral_room_params *params) {
    if (room < 0 || room >= FERAL_MAX_ROOMS || !params) return -1;
    state->rooms[static_cast<size_t>(room)] = *params;
    return 0;
}

int feral_state_add_room_send(feral_state *state, int input, int room, float gain) {
    if (input < 0 || input >= state->inputs || room < 0 || room >= FERAL_MAX_ROOMS) return -1;
    state->roomSend[static_cast<size_t>(room) * state->inputs + input] += gain;
    return 0;
}

int feral_state_set_room_send_line(feral_state *state, int input, int room, int line) {
    if (input < 0 || input >= state->inputs || room < 0 || room >= FERAL_MAX_ROOMS || line < -1 || line >= FERAL_ROOM_LINES)
        return -1;
    state->roomSendLine[static_cast<size_t>(room) * state->inputs + input] = static_cast<int8_t>(line);
    return 0;
}

int feral_state_add_room_output(feral_state *state, int room, int line, int output, float gain) {
    if (room < 0 || room >= FERAL_MAX_ROOMS || line < 0 || line >= FERAL_ROOM_LINES || output < 0 || output >= state->outputs)
        return -1;
    state->taps[output].push_back({roomBus(room, line), kTapBus, gain, 0});
    return 0;
}

int feral_state_set_reflections(feral_state *state, int input, int count, const float *delays, const float *gains,
                                const feral_biquad *filter) {
    if (input < 0 || input >= state->inputs || count < 0 || count > FERAL_MAX_REFLECTIONS) return -1;
    if (count > 0 && (!delays || !gains)) return -1;
    if (state->reflections.empty()) state->reflections.resize(static_cast<size_t>(state->inputs));
    Reflections &r = state->reflections[static_cast<size_t>(input)];
    r = Reflections{};
    r.count = count;
    for (int k = 0; k < count; ++k) {
        r.delay[k] = delays[k];
        r.gain[k] = gains[k];
    }
    for (int b = 0; b < FERAL_REFLECTION_FILTER; ++b) r.filter[b] = filter ? filter[b] : kFlat;
    return 0;
}

int feral_state_add_reflection_output(feral_state *state, int input, int reflection, int output, float gain) {
    if (input < 0 || input >= state->inputs || reflection < 0 || reflection >= FERAL_MAX_REFLECTIONS || output < 0 ||
        output >= state->outputs)
        return -1;
    state->taps[output].push_back({reflectionBus(input, reflection), kTapBus, gain, 0});
    return 0;
}

size_t feral_state_tap_count(const feral_state *state) {
    size_t n = 0;
    for (const auto &list : state->taps) n += list.size();
    return n;
}

int feral_core_publish(feral_core *core, feral_state *state, int fade_frames) {
    if (!state->finish(core->maxDelay)) {
        delete state;
        return -1;
    }
    state->fadeFrames = std::max(0, fade_frames);
    std::lock_guard<std::mutex> lock(core->controlMutex);
    state->sequence = core->nextSequence++;
    core->published.push_back(state);
    core->liveStates.fetch_add(1, std::memory_order_relaxed);
    core->latest.store(state, std::memory_order_release);
    return 0;
}

int feral_core_publish_gains(feral_core *core, const float *gains, int inputs, int outputs) {
    if (inputs < 0 || outputs < 0 || inputs > FERAL_MAX_CHANNELS || outputs > FERAL_MAX_CHANNELS) return -1;
    if (inputs * outputs > 0 && !gains) return -1;
    feral_state *state = feral_state_create(inputs, outputs);
    for (int out = 0; out < outputs; ++out)
        for (int in = 0; in < inputs; ++in)
            if (float g = gains[out * inputs + in]; g != 0.0f) state->taps[out].push_back({in, FERAL_TAP_GAIN, g, 0});
    return feral_core_publish(core, state, 0);
}

size_t feral_core_collect(feral_core *core) {
    std::lock_guard<std::mutex> lock(core->controlMutex);
    const uint64_t inUse = core->acknowledged.load(std::memory_order_acquire);
    auto &list = core->published;
    // Never free the newest: the audio thread may load it at any moment.
    size_t freeable = 0;
    while (freeable + 1 < list.size() && list[freeable]->sequence < inUse) ++freeable;
    for (size_t i = 0; i < freeable; ++i) delete list[i];
    list.erase(list.begin(), list.begin() + static_cast<std::ptrdiff_t>(freeable));
    core->liveStates.fetch_sub(freeable, std::memory_order_relaxed);

    const uint64_t monitorInUse = core->monitorAcknowledged.load(std::memory_order_acquire);
    auto &monitors = core->monitors;
    size_t old = 0;
    while (old + 1 < monitors.size() && monitors[old]->sequence < monitorInUse) ++old;
    for (size_t i = 0; i < old; ++i) delete monitors[i];
    monitors.erase(monitors.begin(), monitors.begin() + static_cast<std::ptrdiff_t>(old));

    const uint64_t venueInUse = core->venueAcknowledged.load(std::memory_order_acquire);
    auto &venues = core->venues;
    size_t oldVenues = 0;
    while (oldVenues + 1 < venues.size() && venues[oldVenues]->sequence < venueInUse) ++oldVenues;
    for (size_t i = 0; i < oldVenues; ++i) delete venues[i];
    venues.erase(venues.begin(), venues.begin() + static_cast<std::ptrdiff_t>(oldVenues));
    return freeable;
}

size_t feral_core_live_states(const feral_core *core) {
    return core->liveStates.load(std::memory_order_relaxed);
}

void feral_core_audio_detached(feral_core *core) {
    std::lock_guard<std::mutex> lock(core->controlMutex);
    core->current = nullptr;
    // Start again from silence: no taps playing, empty delay lines, filters at rest.
    std::fill(core->voiceCount.begin(), core->voiceCount.end(), 0);
    core->voiceOutputs = 0;
    core->activeTaps.store(0, std::memory_order_relaxed);
    for (auto &r : core->outputRuntime) r = OutputRuntime{};
    for (auto &r : core->inputRuntime) r = InputRuntime{};
    const size_t length = core->lineMask + 1;
    for (int in = 0; in < core->inputLinesUsed; ++in) std::memset(core->inputLine(in).data, 0, length * sizeof(float));
    for (int in = 0; in < core->preLinesUsed; ++in) std::memset(core->preLine(in).data, 0, length * sizeof(float));
    core->preLinesUsed = 0;
    for (int out = 0; out < core->outputLinesUsed; ++out) std::memset(core->outputLine(out).data, 0, length * sizeof(float));
    core->inputLinesUsed = core->outputLinesUsed = 0;
    // The reverb starts again empty.
    for (auto *room : core->rooms) room->stop();
    for (auto *room : core->soloRooms) room->stop();
    std::fill(core->soloBusSignals, core->soloBusSignals + kRoomBuses, nullptr);
    core->soloBusesSet = false;
    for (auto &row : core->roomSendNow) std::fill(row, row + FERAL_MAX_CHANNELS, 0.0f);
    std::memset(static_cast<void *>(core->reflectionVoices), 0,
                static_cast<size_t>(FERAL_MAX_CHANNELS) * FERAL_MAX_REFLECTIONS * sizeof(ReflectionVoice));
    for (auto &f : core->reflectionFilter) f = ReflectionFilter{{kFlat, kFlat}, {}, {}, false};
    for (int in = 0; in < core->reflectionLinesUsed; ++in) std::memset(core->reflectionLine(in).data, 0, length * sizeof(float));
    core->reflectionLinesUsed = 0;
    std::fill(core->busSignals, core->busSignals + kBuses, nullptr);
    core->busesSet = 0;
    core->reverbRunning = false;
    // The meters fall to silence; nothing is playing.
    core->inputPowerState.fill(0);
    core->outputPowerState.fill(0);
    for (int i = 0; i < FERAL_MAX_CHANNELS; ++i) {
        core->inputPower[i].store(0, std::memory_order_relaxed);
        core->outputPower[i].store(0, std::memory_order_relaxed);
        core->inputReduction[i].store(0, std::memory_order_relaxed);
        core->gateReduction[i].store(0, std::memory_order_relaxed);
        for (int b = 0; b < FERAL_COMP_BANDS; ++b) core->bandReduction[i * FERAL_COMP_BANDS + b].store(0, std::memory_order_relaxed);
    }
    core->meteredInputs = core->meteredOutputs = 0;
    RenderState *newest = core->latest.load(std::memory_order_acquire);
    // Nothing reads the older states now; the newest stays for the next start.
    core->acknowledged.store(newest ? newest->sequence : 0, std::memory_order_release);
    core->binauralRunning = false;
    // The venue starts again from silence.
    core->venueStart = core->venueClock;
    core->venueRoom->stop();
    core->venueRunning = false;
    if (feral_venue *v = core->venueLatest.load(std::memory_order_acquire)) {
        core->venueAcknowledged.store(v->sequence, std::memory_order_release);
        core->venue = v;
    }
    if (feral_monitor *m = core->monitorLatest.load(std::memory_order_acquire)) {
        core->monitorAcknowledged.store(m->sequence, std::memory_order_release);
        core->monitorSeen = m->sequence;
    }
}

int feral_core_start_measure(feral_core *core, feral_measure *measure) {
    if (!measure) return -1;
    measure->position.store(0);
    measure->done.store(0);
    core->measureLatest.store(measure);
    return 0;
}

int feral_core_stop_measure(feral_core *core, feral_measure *measure) {
    feral_measure *expected = measure;
    core->measureLatest.compare_exchange_strong(expected, nullptr);
    // A buffer that had already picked it up may still be using it: wait until none is running, or
    // one has finished since (every later buffer sees none). With no audio running, none is.
    const uint64_t seen = core->blocksDone.load();
    for (int i = 0; i < 1000; ++i) {
        if (!core->inBlock.load() || core->blocksDone.load() != seen) return 0;
        std::this_thread::sleep_for(std::chrono::milliseconds(1));
    }
    return -1;
}

void feral_core_set_test_signal(feral_core *core, int kind, float level_db, float sine_hz) {
    core->testGain.store(std::pow(10.0f, level_db / 20.0f), std::memory_order_relaxed);
    core->testHz.store(sine_hz > 0 ? sine_hz : 1000, std::memory_order_relaxed);
    core->testKind.store(kind, std::memory_order_relaxed);
}

void feral_core_read_meters(feral_core *core, float *input_peak, float *input_rms, int inputs,
                            float *output_peak, float *output_rms, int outputs) {
    inputs = std::clamp(inputs, 0, FERAL_MAX_CHANNELS);
    outputs = std::clamp(outputs, 0, FERAL_MAX_CHANNELS);
    for (int i = 0; i < inputs; ++i) {
        if (input_peak) input_peak[i] = core->inputPeak[i].exchange(0, std::memory_order_relaxed);
        if (input_rms) input_rms[i] = std::sqrt(core->inputPower[i].load(std::memory_order_relaxed));
    }
    for (int o = 0; o < outputs; ++o) {
        if (output_peak) output_peak[o] = core->outputPeak[o].exchange(0, std::memory_order_relaxed);
        if (output_rms) output_rms[o] = std::sqrt(core->outputPower[o].load(std::memory_order_relaxed));
    }
}

feral_monitor *feral_monitor_create(int left_output, int right_output, float gain) {
    auto *m = new feral_monitor;
    m->left = left_output >= 0 && left_output < FERAL_MAX_CHANNELS ? left_output : -1;
    m->right = right_output >= 0 && right_output < FERAL_MAX_CHANNELS ? right_output : -1;
    m->gain = std::isfinite(gain) ? gain : 0.0f;
    m->speakers.reserve(16);
    return m;
}

int feral_monitor_add_speaker(feral_monitor *monitor, int output, float gain, int delay, const float *left,
                              const float *right, int length) {
    if (output < 0 || output >= FERAL_MAX_CHANNELS || delay < 0 || delay > FERAL_MONITOR_MAX_DELAY) return -1;
    if (!left || !right || length <= 0 || !std::isfinite(gain)) return -1;
    if (monitor->speakers.size() >= static_cast<size_t>(FERAL_MAX_CHANNELS)) return -1;
    feral_monitor::Speaker s;
    s.output = output;
    s.gain = gain;
    s.delay = delay;
    const int p = feral::monitorSpectra(left, right, length, s.spectra);
    monitor->partitions = std::max(monitor->speakers.empty() ? 1 : monitor->partitions, p);
    monitor->speakers.push_back(std::move(s));
    return 0;
}

void feral_monitor_destroy(feral_monitor *monitor) { delete monitor; }

feral_venue *feral_venue_create(void) {
    auto *v = new feral_venue;
    v->room = feral_room_defaults(48000);
    return v;
}

int feral_venue_add_mic(feral_venue *venue, int input) {
    if (!venue || input < 0 || input >= FERAL_MAX_CHANNELS || venue->isMic[input]) return -1;
    if (venue->mics.size() >= static_cast<size_t>(FERAL_VENUE_MAX_MICS)) return -1;
    venue->isMic[input] = true;
    venue->mics.push_back(feral_venue::Mic{input, {}, {}});
    return static_cast<int>(venue->mics.size()) - 1;
}

static bool venuePath(feral_venue *venue, int mic, int channel, float gain, float delay) {
    return venue && mic >= 0 && mic < static_cast<int>(venue->mics.size()) && channel >= 0 && channel < FERAL_MAX_CHANNELS &&
           std::isfinite(gain) && std::isfinite(delay) && delay >= 0;
}
static uint32_t venueDelay(float delay) {
    // Clamped to the longest delay at 192 kHz; the core clamps again to its own rate.
    return static_cast<uint32_t>(std::lround(std::min(delay, static_cast<float>(FERAL_VENUE_MAX_DELAY * 192000))));
}

int feral_venue_add_speaker_path(feral_venue *venue, int mic, int output, float gain, float delay) {
    if (!venuePath(venue, mic, output, gain, delay)) return -1;
    venue->mics[static_cast<size_t>(mic)].speakers.push_back({output, gain, venueDelay(delay)});
    venue->outputsHeard = std::max(venue->outputsHeard, output + 1);
    if (std::find(venue->speakers.begin(), venue->speakers.end(), output) == venue->speakers.end()) {
        venue->speakers.push_back(output);
    }
    return 0;
}

int feral_venue_add_performer_path(feral_venue *venue, int mic, int input, float gain, float delay) {
    if (!venuePath(venue, mic, input, gain, delay)) return -1;
    if (venue->isMic[input]) return 0;
    venue->mics[static_cast<size_t>(mic)].performers.push_back({input, gain, venueDelay(delay)});
    venue->inputsHeard = std::max(venue->inputsHeard, input + 1);
    if (std::find(venue->performers.begin(), venue->performers.end(), input) == venue->performers.end()) {
        venue->performers.push_back(input);
    }
    return 0;
}

void feral_venue_set_room(feral_venue *venue, const feral_room_params *room, float speaker_gain, float performer_gain,
                          float mic_gain) {
    if (!venue || !room) return;
    venue->room = *room;
    auto finite = [](float g) { return std::isfinite(g) ? g : 0.0f; };
    venue->roomSpeakerGain = finite(speaker_gain);
    venue->roomPerformerGain = finite(performer_gain);
    venue->roomMicGain = finite(mic_gain);
}

void feral_venue_destroy(feral_venue *venue) { delete venue; }

void feral_core_set_venue(feral_core *core, feral_venue *venue) {
    if (!venue) venue = new feral_venue;
    std::lock_guard<std::mutex> lock(core->controlMutex);
    // A performer added before its input became a mic is dropped: a mic never hears itself directly.
    for (auto &m : venue->mics) {
        m.performers.erase(std::remove_if(m.performers.begin(), m.performers.end(),
                                          [&](const feral_venue::Path &p) { return venue->isMic[p.channel]; }),
                           m.performers.end());
    }
    venue->performers.erase(std::remove_if(venue->performers.begin(), venue->performers.end(),
                                           [&](int in) { return venue->isMic[in]; }),
                            venue->performers.end());
    const uint32_t longest = static_cast<uint32_t>(FERAL_VENUE_MAX_DELAY * core->sampleRate);
    for (auto &m : venue->mics) {
        for (auto &p : m.speakers) p.delay = std::min(p.delay, longest);
        for (auto &p : m.performers) p.delay = std::min(p.delay, longest);
    }
    venue->sequence = core->nextVenue++;
    core->venues.push_back(venue);
    core->venueLatest.store(venue, std::memory_order_release);
}

int feral_core_venue_mics(const feral_core *core) { return core->venueMics.load(std::memory_order_relaxed); }

void feral_core_set_monitor(feral_core *core, feral_monitor *monitor) {
    if (!monitor) return;
    std::lock_guard<std::mutex> lock(core->controlMutex);
    if (!core->binaural) core->binaural = new feral::BinauralRuntime(FERAL_MAX_CHANNELS);
    monitor->sequence = core->nextMonitor++;
    core->monitors.push_back(monitor);
    core->monitorLatest.store(monitor, std::memory_order_release);
}

void feral_core_set_listen(feral_core *core, int input, int solo, float pfl_left, float pfl_right) {
    if (input < 0 || input >= FERAL_MAX_CHANNELS) return;
    core->solo[input].store(solo ? 1 : 0, std::memory_order_relaxed);
    core->pflLeft[input].store(std::isfinite(pfl_left) ? pfl_left : 0.0f, std::memory_order_relaxed);
    core->pflRight[input].store(std::isfinite(pfl_right) ? pfl_right : 0.0f, std::memory_order_relaxed);
}

void feral_core_clear_listen(feral_core *core) {
    for (int i = 0; i < FERAL_MAX_CHANNELS; ++i) feral_core_set_listen(core, i, 0, 0, 0);
}

void feral_core_set_analysis_input(feral_core *core, int input) {
    core->analysisInput.store(input >= 0 && input < FERAL_MAX_CHANNELS ? input : -1, std::memory_order_relaxed);
}

void feral_core_set_timecode_input(feral_core *core, int input) {
    core->timecodeInput.store(input >= 0 && input < FERAL_MAX_CHANNELS ? input : -1, std::memory_order_relaxed);
}

int feral_core_read_timecode(feral_core *core, float *out, int frames, uint64_t *position) {
    const uint64_t written = core->timecodeWritten.load(std::memory_order_acquire);
    uint64_t from = *position;
    if (from > written) from = written; // the tap started again
    if (written - from > FERAL_TIMECODE_FRAMES) from = written - FERAL_TIMECODE_FRAMES;
    const int n = static_cast<int>(std::min<uint64_t>(written - from, static_cast<uint64_t>(std::max(frames, 0))));
    for (int k = 0; k < n; ++k) {
        out[k] = core->timecodeRing[static_cast<size_t>((from + static_cast<uint64_t>(k)) & (FERAL_TIMECODE_FRAMES - 1))]
                     .load(std::memory_order_relaxed);
    }
    *position = from + static_cast<uint64_t>(n);
    return n;
}

uint64_t feral_core_read_analysis(feral_core *core, float *pre, float *post, int frames) {
    frames = std::clamp(frames, 0, FERAL_ANALYSIS_FRAMES);
    const uint64_t written = core->analysisWritten.load(std::memory_order_acquire);
    const uint64_t have = std::min<uint64_t>(written, static_cast<uint64_t>(frames));
    const int zeros = frames - static_cast<int>(have);
    for (int n = 0; n < zeros; ++n) pre[n] = post[n] = 0;
    for (uint64_t k = 0; k < have; ++k) {
        const size_t i = static_cast<size_t>((written - have + k) & (FERAL_ANALYSIS_FRAMES - 1));
        pre[zeros + k] = core->analysisPre[i].load(std::memory_order_relaxed);
        post[zeros + k] = core->analysisPost[i].load(std::memory_order_relaxed);
    }
    return written;
}

void feral_core_read_band_reduction(feral_core *core, float *reduction_db, int inputs) {
    inputs = std::clamp(inputs, 0, FERAL_MAX_CHANNELS);
    for (int i = 0; i < inputs * FERAL_COMP_BANDS; ++i) reduction_db[i] = core->bandReduction[i].exchange(0, std::memory_order_relaxed);
}

void feral_core_read_gate_reduction(feral_core *core, float *reduction_db, int inputs) {
    inputs = std::clamp(inputs, 0, FERAL_MAX_CHANNELS);
    for (int i = 0; i < inputs; ++i) reduction_db[i] = core->gateReduction[i].exchange(0, std::memory_order_relaxed);
}

void feral_core_read_reduction(feral_core *core, float *reduction_db, int inputs) {
    inputs = std::clamp(inputs, 0, FERAL_MAX_CHANNELS);
    for (int i = 0; i < inputs; ++i) reduction_db[i] = core->inputReduction[i].exchange(0, std::memory_order_relaxed);
}

}

namespace {

// Built before main, so the audio thread never runs a static initialiser (which may take a lock).
const std::vector<Tap> kNoTaps;
const feral_output_params kPlain = feral_output_defaults();
const feral_input_params kNone = feral_input_defaults();
const feral_motion_params kStill = {0, 0, 1};

/// Fills the core's test buffer with the generated signal. Audio thread only.
const float *generateTestSignal(feral_core *core, int frames) {
    const int kind = core->testKind.load(std::memory_order_relaxed);
    if (kind == FERAL_TEST_OFF || frames > FERAL_TEST_MAX_FRAMES) {
        core->testLastGain = 0;
        return nullptr;
    }
    float *y = core->testBuffer.data();
    if (kind == FERAL_TEST_SINE) {
        // RMS of a sine is its peak over sqrt 2.
        const double step = 2 * M_PI * core->testHz.load(std::memory_order_relaxed) / core->sampleRate;
        for (int n = 0; n < frames; ++n) {
            y[n] = static_cast<float>(std::sqrt(2.0) * std::sin(core->testPhase));
            core->testPhase += step;
        }
        core->testPhase = std::fmod(core->testPhase, 2 * M_PI);
    } else {
        // White noise (xorshift32) through Paul Kellet's pink filter, scaled to an RMS of 1.
        float *b = core->pink;
        uint32_t r = core->testRandom;
        for (int n = 0; n < frames; ++n) {
            r ^= r << 13; r ^= r >> 17; r ^= r << 5;
            const float w = static_cast<float>(r) * (2.0f / 4294967296.0f) - 1.0f;
            b[0] = 0.99886f * b[0] + w * 0.0555179f;
            b[1] = 0.99332f * b[1] + w * 0.0750759f;
            b[2] = 0.96900f * b[2] + w * 0.1538520f;
            b[3] = 0.86650f * b[3] + w * 0.3104856f;
            b[4] = 0.55000f * b[4] + w * 0.5329522f;
            b[5] = -0.7616f * b[5] - w * 0.0168980f;
            y[n] = (b[0] + b[1] + b[2] + b[3] + b[4] + b[5] + b[6] + w * 0.5362f) * 0.5667f;
            b[6] = w * 0.115926f;
        }
        core->testRandom = r;
    }
    // Ramp from the last buffer's level, so switching on or changing level does not click.
    const float g0 = core->testLastGain, g1 = core->testGain.load(std::memory_order_relaxed);
    const float step = (g1 - g0) / static_cast<float>(frames);
    for (int n = 0; n < frames; ++n) y[n] *= g0 + step * static_cast<float>(n + 1);
    core->testLastGain = g1;
    return y;
}

// y += g * x
inline void accumulate(float *y, const float *x, float g, int frames) {
    for (int n = 0; n < frames; ++n) y[n] += g * x[n];
}

// y += (g0 + (g1 - g0) * (n + 1) / frames) * x: reaches g1 exactly on the buffer's last sample.
inline void accumulateRamp(float *y, const float *x, float g0, float g1, int frames) {
    const float step = (g1 - g0) / static_cast<float>(frames);
    for (int n = 0; n < frames; ++n) y[n] += (g0 + step * static_cast<float>(n + 1)) * x[n];
}

/// Matches the playing voices to a new state's taps, output by output (both lists are sorted by
/// key). Matched voices take the new targets, new taps start silent at their delay, and voices
/// whose tap is gone fade out. Audio thread; no allocation.
void mergeState(feral_core *core, const RenderState *next) {
    const int fade = next->fadeFrames;
    const int outputs = std::max(core->voiceOutputs, next->outputs);
    for (int out = 0; out < outputs; ++out) {
        Voice *old = core->outputVoices(out);
        const int oldCount = core->voiceCount[out];
        const std::vector<Tap> &taps = out < next->outputs ? next->taps[out] : kNoTaps;
        Voice *merged = core->mergeScratch.data();
        int count = 0, i = 0;
        size_t j = 0;
        while (i < oldCount || j < taps.size()) {
            Voice v;
            if (j == taps.size() || (i < oldCount && old[i].before(taps[j]))) {
                v = old[i++];
                v.target = 0;
                v.live = false;
            } else if (i == oldCount || !old[i].sameKey(taps[j])) {
                const Tap &t = taps[j++];
                v = Voice{t.input, t.kind, 0, t.gain, 0, true, {}};
                v.delay.reset(t.delay);
            } else {
                v = old[i++];
                const Tap &t = taps[j++];
                v.target = t.gain;
                v.live = true;
                v.delay.target = t.delay;
            }
            v.fadeLeft = std::max(v.fadeLeft, fade);
            merged[count++] = v; // keys are distinct per output, so count stays within kVoicesPerOutput
        }
        std::copy(merged, merged + count, old);
        core->voiceCount[out] = count;
    }
    core->voiceOutputs = outputs;
}

/// Runs EQ bands in place on y: each band moves from cur to target over the buffer (transposed
/// direct form II). A band whose coefficients change runs on its own, interpolated; the steady bands
/// then run together sample by sample, which lets the processor overlap them (each band alone is one
/// long chain of dependent multiplies). Bands in series commute, so the order does not change the result.
void runEQ(feral_biquad *cur, float *z1s, float *z2s, const feral_biquad *target, int bands, float *y, int frames) {
    const float inv = 1.0f / static_cast<float>(frames);
    static_assert(FERAL_BUS_EQ_BANDS >= FERAL_EQ_BANDS && FERAL_BUS_EQ_BANDS >= FERAL_INPUT_EQ_BANDS);
    feral_biquad steady[FERAL_BUS_EQ_BANDS];
    float s1[FERAL_BUS_EQ_BANDS], s2[FERAL_BUS_EQ_BANDS];
    int steadyBand[FERAL_BUS_EQ_BANDS];
    int steadyCount = 0;
    for (int b = 0; b < bands; ++b) {
        feral_biquad c = cur[b];
        const feral_biquad &t = target[b];
        if (c != t) {
            float z1 = z1s[b], z2 = z2s[b];
            const feral_biquad d = {(t.b0 - c.b0) * inv, (t.b1 - c.b1) * inv, (t.b2 - c.b2) * inv,
                                    (t.a1 - c.a1) * inv, (t.a2 - c.a2) * inv};
            for (int n = 0; n < frames; ++n) {
                c.b0 += d.b0; c.b1 += d.b1; c.b2 += d.b2; c.a1 += d.a1; c.a2 += d.a2;
                const float x = y[n];
                const float v = c.b0 * x + z1;
                z1 = c.b1 * x - c.a1 * v + z2;
                z2 = c.b2 * x - c.a2 * v;
                y[n] = v;
            }
            cur[b] = t;
            z1s[b] = flushTiny(z1);
            z2s[b] = flushTiny(z2);
        } else if (!isFlat(c)) {
            steady[steadyCount] = c;
            s1[steadyCount] = z1s[b];
            s2[steadyCount] = z2s[b];
            steadyBand[steadyCount++] = b;
        }
    }
    if (steadyCount > 0) {
        for (int n = 0; n < frames; ++n) {
            float x = y[n];
            for (int k = 0; k < steadyCount; ++k) {
                const feral_biquad &c = steady[k];
                const float v = c.b0 * x + s1[k];
                s1[k] = c.b1 * x - c.a1 * v + s2[k];
                s2[k] = c.b2 * x - c.a2 * v;
                x = v;
            }
            y[n] = x;
        }
        for (int k = 0; k < steadyCount; ++k) {
            z1s[steadyBand[k]] = flushTiny(s1[k]);
            z2s[steadyBand[k]] = flushTiny(s2[k]);
        }
    }
}

/// Runs one output's processing in place on y. Audio thread.
void processOutput(feral_core *core, int out, const feral_output_params &p, float release,
                   const feral_motion_params &motion, uint32_t block, float *y, int frames) {
    OutputRuntime &r = core->outputRuntime[out];
    const float targetMute = p.mute ? 0.0f : 1.0f;
    if (!r.started) {
        r.started = true;
        r.delay.reset(p.delay);
        std::copy(p.eq, p.eq + FERAL_EQ_BANDS, r.eq);
        std::fill(r.z1, r.z1 + FERAL_EQ_BANDS, 0.0f);
        std::fill(r.z2, r.z2 + FERAL_EQ_BANDS, 0.0f);
        r.gain = p.gain;
        r.mute = targetMute;
        r.envelope = 0;
    }
    const float inv = 1.0f / static_cast<float>(frames);

    // Alignment delay. The line is always written, so a delay set later has the history it needs.
    DelayLine line = core->outputLine(out);
    line.write(block, y, frames);
    r.delay.target = p.delay;
    if (r.delay.current != 0 || r.delay.target != 0 || r.delay.length != 0) {
        const DelayPlan plan = advance(r.delay, motion, frames);
        std::fill(y, y + frames, 0.0f);
        line.accumulate(block, frames, plan, 1, 1, y);
    }

    // EQ.
    runEQ(r.eq, r.z1, r.z2, p.eq, FERAL_EQ_BANDS, y, frames);

    // Trim and polarity.
    if (r.gain != p.gain) {
        const float g0 = r.gain, step = (p.gain - g0) * inv;
        for (int n = 0; n < frames; ++n) y[n] *= g0 + step * static_cast<float>(n + 1);
        r.gain = p.gain;
    } else if (r.gain != 1) {
        for (int n = 0; n < frames; ++n) y[n] *= r.gain;
    }

    // Limiter: the follower jumps to any higher peak at once and decays at the release rate, and the
    // gain brings the follower down to the threshold, so no sample leaves above it.
    if (p.limiter_threshold > 0) {
        const float threshold = p.limiter_threshold;
        float env = r.envelope;
        for (int n = 0; n < frames; ++n) {
            env = std::max(std::fabs(y[n]), env * release);
            if (env > threshold) y[n] *= threshold / env;
        }
        r.envelope = flushTiny(env);
    } else {
        r.envelope = 0;
    }

    // Mute.
    if (r.mute != targetMute) {
        const float m0 = r.mute, step = (targetMute - m0) * inv;
        for (int n = 0; n < frames; ++n) y[n] *= m0 + step * static_cast<float>(n + 1);
        r.mute = targetMute;
    } else if (r.mute == 0) {
        std::fill(y, y + frames, 0.0f);
    }
}

/// Meters one block of a channel (x null is silence): its peak joins the peak not yet read, and its
/// mean square moves the running average by `a`. Audio thread only.
void meterBlock(const float *x, int frames, float a, float &state, std::atomic<float> &peak, std::atomic<float> &power) {
    float p = 0, sum = 0;
    if (x) {
        for (int n = 0; n < frames; ++n) {
            const float v = x[n];
            p = std::max(p, std::fabs(v));
            sum += v * v;
        }
    }
    state = flushTiny(state + a * (sum / static_cast<float>(frames) - state));
    power.store(state, std::memory_order_relaxed);
    // The reader may zero the peak between this load and store; then this block's peak is kept, as it should be.
    if (p > peak.load(std::memory_order_relaxed)) peak.store(p, std::memory_order_relaxed);
}

/// Compresses y in place: the follower moves towards each sample's level (the detector's, when
/// given) at the attack rate going up and the release rate coming down, and above the threshold the
/// gain brings the level to threshold * (level / threshold)^(1 / ratio). Returns the lowest gain.
float compress(float *y, const float *detector, float &envelope, float threshold, float ratio, float attack,
               float release, int frames) {
    const float slope = 1.0f / ratio - 1.0f;
    float env = envelope, deepest = 1;
    for (int n = 0; n < frames; ++n) {
        const float level = detector ? detector[n] : std::fabs(y[n]);
        env = level > env ? attack * env + (1 - attack) * level : release * env + (1 - release) * level;
        if (env > threshold) {
            const float g = std::pow(env / threshold, slope);
            deepest = std::min(deepest, g);
            y[n] *= g;
        }
    }
    envelope = flushTiny(env);
    return deepest;
}

/// The inputs linked with `in` (by feral_input_params.link, a ring: a stereo pair links each side to
/// the other; a multichannel stem links each channel to the next and the last back to the first),
/// `in` first, in link order, up to FERAL_LINK_MAX. Only busy inputs not yet `taken` join.
int linkRing(const RenderState *next, int in, int lines, const bool *busy, const bool *taken, int *members) {
    int count = 0;
    int at = in;
    while (count < FERAL_LINK_MAX) {
        members[count++] = at;
        const int link = next && at < next->inputs ? next->inputParams[at].link : -1;
        if (link < 0 || link >= lines || !busy[link] || taken[link]) break;
        bool seen = false;
        for (int k = 0; k < count; ++k) seen = seen || members[k] == link;
        if (seen) break;
        at = link;
    }
    return count;
}

/// Gates or expands y in place by its key (key: the key-filtered level, the louder side's for a
/// linked pair). The key's level follows peaks at once and falls over about 10 ms (kGateFall per
/// sample), so a low note does not open and close the gate within its own cycle. Returns the lowest gain.
float gate(float *y, const float *key, InputRuntime &r, const feral_input_params &p, float fall, int frames) {
    float level = r.gateLevel, g = r.gateGain, hold = r.gateHold, deepest = 1;
    bool open = r.gateOpen;
    const bool expander = p.gate_ratio > 0;
    for (int n = 0; n < frames; ++n) {
        const float k = key[n];
        level = k > level ? k : level * fall;
        float target;
        if (level >= p.gate_open) {
            open = true;
            hold = p.gate_hold;
            target = 1;
        } else if (open && (level >= p.gate_close || hold > 0)) {
            if (level < p.gate_close) hold -= 1;
            target = 1;
        } else {
            open = false;
            target = expander && level > 0 ? std::max(p.gate_floor, std::pow(level / p.gate_open, p.gate_ratio)) : p.gate_floor;
        }
        if (g < target) g = std::min(target, g + p.gate_attack);
        else if (g > target) g = std::max(target, g * p.gate_release);
        y[n] *= g;
        deepest = std::min(deepest, g);
    }
    r.gateLevel = flushTiny(level);
    r.gateGain = g;
    r.gateHold = hold;
    r.gateOpen = open;
    return deepest;
}

/// y *= gain, ramping from `now` to `target` over the block when they differ; now becomes target.
void rampGain(float *y, float &now, float target, int frames) {
    if (now != target) {
        const float g0 = now, step = (target - g0) / static_cast<float>(frames);
        for (int n = 0; n < frames; ++n) y[n] *= g0 + step * static_cast<float>(n + 1);
        now = target;
    } else if (now != 1) {
        for (int n = 0; n < frames; ++n) y[n] *= now;
    }
}

/// Runs one processing block of the first `lines` inputs' EQ and compressor, and points
/// core->inputSources at what each input plays: the input itself when it has no processing (and
/// none is still settling), otherwise its processed copy. Audio thread; no allocation.
void processInputs(feral_core *core, const RenderState *next, const float *const *raw, int lines, int frames,
                   uint32_t block, const feral_motion_params &motion) {
    bool busy[FERAL_MAX_CHANNELS], hasEQ[FERAL_MAX_CHANNELS];
    for (int in = 0; in < lines; ++in) {
        const feral_input_params &p = next && in < next->inputs ? next->inputParams[in] : kNone;
        InputRuntime &r = core->inputRuntime[in];
        // Every input's own delay line is written, so a delay set later has the history it needs.
        DelayLine line = core->preLine(in);
        line.write(block, raw[in], frames);
        bool eq = false;
        for (int b = 0; b < FERAL_INPUT_EQ_BANDS; ++b) eq = eq || !isFlat(p.eq[b]) || !isFlat(r.eq[b]);
        const bool delayed = p.delay != 0 || r.delay.current != 0 || r.delay.target != 0 || r.delay.length != 0;
        hasEQ[in] = eq;
        busy[in] = raw[in] && (eq || delayed || p.trim != 1 || r.trim != 1 || p.comp_threshold > 0 || p.multiband ||
                               r.split || p.comp_makeup != 1 || r.makeup != 1 || p.gate_open > 0 || r.gateGain != 1 ||
                               p.buses != 0 || p.dual_band != 0 || r.dualOn);
        core->lateSources[in] = nullptr;
        if (!busy[in]) {
            core->inputSources[in] = raw[in];
            core->lateSources[in] = raw[in];
            r = InputRuntime{};
            continue;
        }
        float *y = core->inputScratch + static_cast<size_t>(in) * FERAL_MAX_FRAMES;
        if (delayed) {
            r.delay.target = p.delay;
            const DelayPlan plan = advance(r.delay, motion, frames);
            std::fill(y, y + frames, 0.0f);
            line.accumulate(block, frames, plan, 1, 1, y);
        } else {
            std::copy(raw[in], raw[in] + frames, y);
        }
        rampGain(y, r.trim, p.trim, frames);
        core->inputSources[in] = y;
    }

    // Gates, after trim and before the EQ. Linked inputs (a stereo pair, or every channel of a
    // multichannel stem: a ring of links) share one key, the loudest member's, so they open and close
    // together. A gate turned off lets its gain rise back to unity at its attack rate.
    {
        const float fall = static_cast<float>(std::exp(-1.0 / (0.010 * core->sampleRate)));
        bool gated[FERAL_MAX_CHANNELS] = {};
        float shared[FERAL_MAX_FRAMES];
        float own[FERAL_MAX_FRAMES];
        int members[FERAL_LINK_MAX];
        const feral_input_params *qs[FERAL_LINK_MAX];
        for (int in = 0; in < lines; ++in) {
            if (!busy[in] || gated[in]) continue;
            const int count = linkRing(next, in, lines, busy, gated, members);
            bool any = false;
            for (int k = 0; k < count; ++k) {
                gated[members[k]] = true;
                qs[k] = next && members[k] < next->inputs ? &next->inputParams[members[k]] : &kNone;
                InputRuntime &r = core->inputRuntime[members[k]];
                any = any || qs[k]->gate_open > 0 || r.gateGain != 1;
            }
            if (!any) continue;
            // Each member's key runs through its own key filter; a ring's key is the loudest of them.
            auto key = [&](int k, float *out) {
                InputRuntime &r = core->inputRuntime[members[k]];
                const float *y = core->inputScratch + static_cast<size_t>(members[k]) * FERAL_MAX_FRAMES;
                std::copy(y, y + frames, out);
                runEQ(r.key, r.kz1, r.kz2, qs[k]->gate_key, FERAL_GATE_KEY_SECTIONS, out, frames);
                for (int n = 0; n < frames; ++n) out[n] = std::fabs(out[n]);
            };
            if (count > 1) {
                key(0, shared);
                for (int k = 1; k < count; ++k) {
                    key(k, own);
                    for (int n = 0; n < frames; ++n) shared[n] = std::max(shared[n], own[n]);
                }
            } else {
                key(0, shared);
            }
            for (int k = 0; k < count; ++k) {
                InputRuntime &r = core->inputRuntime[members[k]];
                float *y = core->inputScratch + static_cast<size_t>(members[k]) * FERAL_MAX_FRAMES;
                feral_input_params q = *qs[k];
                if (q.gate_open <= 0) {
                    // Off: open fully at the attack rate it had (or at once).
                    q.gate_open = q.gate_close = 0;
                    q.gate_floor = 1;
                    q.gate_ratio = 0;
                    q.gate_attack = std::max(q.gate_attack, 1.0f / 480.0f);
                    r.gateOpen = true;
                    r.gateHold = 0;
                }
                const float deepest = gate(y, shared, r, q, fall, frames);
                if (deepest < 1) {
                    const float db = deepest > 0 ? -20.0f * std::log10(deepest) : 120.0f;
                    auto &meter = core->gateReduction[members[k]];
                    if (db > meter.load(std::memory_order_relaxed)) meter.store(db, std::memory_order_relaxed);
                }
            }
        }
    }

    // EQs, after the gates.
    for (int in = 0; in < lines; ++in) {
        if (!busy[in] || !hasEQ[in]) continue;
        const feral_input_params &p = next && in < next->inputs ? next->inputParams[in] : kNone;
        InputRuntime &r = core->inputRuntime[in];
        runEQ(r.eq, r.z1, r.z2, p.eq, FERAL_INPUT_EQ_BANDS, core->inputScratch + static_cast<size_t>(in) * FERAL_MAX_FRAMES, frames);
    }

    // Compressors, after every EQ. Linked inputs (a stereo pair, or a multichannel stem's ring) run
    // together, when their first input comes up: every follower hears the loudest member, so they
    // all duck alike and the image stays put (band by band when multiband).
    bool done[FERAL_MAX_CHANNELS] = {};
    float *ys[FERAL_LINK_MAX];
    int ins[FERAL_LINK_MAX];
    const feral_input_params *qs[FERAL_LINK_MAX];
    bool multiband[FERAL_LINK_MAX];
    float deepestAll[FERAL_LINK_MAX];
    float detector[FERAL_MAX_FRAMES];
    for (int in = 0; in < lines; ++in) {
        if (!busy[in] || done[in]) continue;
        const int count = linkRing(next, in, lines, busy, done, ins);
        for (int k = 0; k < count; ++k) {
            done[ins[k]] = true;
            ys[k] = core->inputScratch + static_cast<size_t>(ins[k]) * FERAL_MAX_FRAMES;
            qs[k] = next && ins[k] < next->inputs ? &next->inputParams[ins[k]] : &kNone;
            deepestAll[k] = 1;
        }
        // The loudest member, sample by sample, of the members that are all (or all not) multiband.
        auto detect = [&](float *const *xs, bool wantMultiband) -> const float * {
            if (count == 1) return nullptr;
            for (int k = 0; k < count; ++k) if (multiband[k] != wantMultiband) return nullptr;
            for (int n = 0; n < frames; ++n) detector[n] = std::fabs(xs[0][n]);
            for (int k = 1; k < count; ++k)
                for (int n = 0; n < frames; ++n) detector[n] = std::max(detector[n], std::fabs(xs[k][n]));
            return detector;
        };
        auto note = [&](std::atomic<float> &meter, float deepest) {
            if (deepest >= 1) return;
            const float db = -20.0f * std::log10(deepest);
            if (db > meter.load(std::memory_order_relaxed)) meter.store(db, std::memory_order_relaxed);
        };

        // Multiband: split each member into bands, compress each band (linked members' bands hear
        // the loudest member's same band), apply the band gains and add the bands back up.
        for (int k = 0; k < count; ++k) {
            InputRuntime &r = core->inputRuntime[ins[k]];
            multiband[k] = qs[k]->multiband != 0;
            if (multiband[k] && !r.split) {
                r.split = true;
                std::copy(qs[k]->crossover, qs[k]->crossover + FERAL_CROSSOVER_SECTIONS, r.crossover);
                std::fill(r.xz1, r.xz1 + FERAL_CROSSOVER_SECTIONS, 0.0f);
                std::fill(r.xz2, r.xz2 + FERAL_CROSSOVER_SECTIONS, 0.0f);
                std::fill(r.bandEnvelope, r.bandEnvelope + FERAL_COMP_BANDS, 0.0f);
                for (int b = 0; b < FERAL_COMP_BANDS; ++b) r.bandGain[b] = qs[k]->bands[b].gain;
            } else if (!multiband[k]) {
                r.split = false;
            }
            if (!multiband[k]) continue;
            float *y = ys[k];
            float *band[FERAL_COMP_BANDS];
            for (int b = 0; b < FERAL_COMP_BANDS; ++b)
                band[b] = core->bandScratch.data() + static_cast<size_t>(k * FERAL_COMP_BANDS + b) * FERAL_MAX_FRAMES;
            const feral_biquad *t = qs[k]->crossover;
            // Low: low-pass twice and the upper crossover's all-pass.
            std::copy(y, y + frames, band[0]);
            runEQ(r.crossover, r.xz1, r.xz2, t, 3, band[0], frames);
            // The rest: high-pass twice, then split again into mid and high.
            std::copy(y, y + frames, band[1]);
            runEQ(r.crossover + 3, r.xz1 + 3, r.xz2 + 3, t + 3, 2, band[1], frames);
            std::copy(band[1], band[1] + frames, band[2]);
            runEQ(r.crossover + 5, r.xz1 + 5, r.xz2 + 5, t + 5, 2, band[1], frames);
            runEQ(r.crossover + 7, r.xz1 + 7, r.xz2 + 7, t + 7, 2, band[2], frames);
        }
        for (int b = 0; b < FERAL_COMP_BANDS; ++b) {
            float *bs[FERAL_LINK_MAX];
            for (int k = 0; k < count; ++k)
                bs[k] = core->bandScratch.data() + static_cast<size_t>(k * FERAL_COMP_BANDS + b) * FERAL_MAX_FRAMES;
            const float *d = detect(bs, true);
            for (int k = 0; k < count; ++k) {
                if (!multiband[k]) continue;
                InputRuntime &r = core->inputRuntime[ins[k]];
                const feral_comp_band &cb = qs[k]->bands[b];
                float deepest = 1;
                if (cb.threshold > 0 && cb.ratio > 1) {
                    deepest = compress(bs[k], d, r.bandEnvelope[b], cb.threshold, cb.ratio, cb.attack, cb.release, frames);
                } else {
                    r.bandEnvelope[b] = 0;
                }
                rampGain(bs[k], r.bandGain[b], cb.gain, frames);
                note(core->bandReduction[ins[k] * FERAL_COMP_BANDS + b], deepest);
                deepestAll[k] = std::min(deepestAll[k], deepest);
            }
        }
        for (int k = 0; k < count; ++k) {
            if (!multiband[k]) continue;
            float *y = ys[k];
            const float *b0 = core->bandScratch.data() + static_cast<size_t>(k * FERAL_COMP_BANDS) * FERAL_MAX_FRAMES;
            for (int n = 0; n < frames; ++n) y[n] = b0[n] + b0[n + FERAL_MAX_FRAMES] + b0[n + 2 * FERAL_MAX_FRAMES];
        }

        // Single band.
        const float *d = detect(ys, false);
        for (int k = 0; k < count; ++k) {
            const int i = ins[k];
            const feral_input_params &q = *qs[k];
            InputRuntime &r = core->inputRuntime[i];
            float *y = ys[k];
            if (!multiband[k]) {
                if (q.comp_threshold > 0 && q.comp_ratio > 1) {
                    deepestAll[k] = compress(y, d, r.envelope, q.comp_threshold, q.comp_ratio, q.comp_attack,
                                             q.comp_release, frames);
                } else {
                    r.envelope = 0;
                }
            }
            rampGain(y, r.makeup, q.comp_makeup, frames);
            note(core->inputReduction[i], deepestAll[k]);
        }
    }

    // A mic's buses, after everything else: the Late bus from a copy, then the Early bus in place.
    // The rest carry the same signal to their room sends.
    for (int in = 0; in < lines; ++in) {
        if (!busy[in]) continue;
        const feral_input_params &p = next && in < next->inputs ? next->inputParams[in] : kNone;
        InputRuntime &r = core->inputRuntime[in];
        float *y = core->inputScratch + static_cast<size_t>(in) * FERAL_MAX_FRAMES;
        if (p.buses == 0) {
            core->lateSources[in] = y;
            if (r.earlyGain != 1 || r.lateGain != 1) r.earlyGain = r.lateGain = 1;
            if (p.dual_band != 0) {
                // The room sends keep the whole signal; the taps get the two bands' weights.
                float *late = core->lateScratch + static_cast<size_t>(in) * FERAL_MAX_FRAMES;
                std::copy(y, y + frames, late);
                core->lateSources[in] = late;
                if (!r.dualOn) {
                    // Starting: the new crossover at once (from silence), the gains from where they are.
                    r.dualOn = true;
                    std::copy(p.dual_split, p.dual_split + FERAL_DUAL_SECTIONS, r.dual);
                    std::fill(r.dz1, r.dz1 + FERAL_DUAL_SECTIONS, 0.0f);
                    std::fill(r.dz2, r.dz2 + FERAL_DUAL_SECTIONS, 0.0f);
                    r.dualLow = r.dualHigh = 1;
                }
                float high[FERAL_MAX_FRAMES];
                std::copy(y, y + frames, high);
                runEQ(r.dual, r.dz1, r.dz2, p.dual_split, 2, y, frames);
                runEQ(r.dual + 2, r.dz1 + 2, r.dz2 + 2, p.dual_split + 2, 2, high, frames);
                rampGain(y, r.dualLow, p.dual_low, frames);
                rampGain(high, r.dualHigh, p.dual_high, frames);
                for (int n = 0; n < frames; ++n) y[n] += high[n];
            } else {
                r.dualOn = false;
            }
            continue;
        }
        float *late = core->lateScratch + static_cast<size_t>(in) * FERAL_MAX_FRAMES;
        std::copy(y, y + frames, late);
        runEQ(r.lateEQ, r.lz1, r.lz2, p.late_eq, FERAL_BUS_EQ_BANDS, late, frames);
        rampGain(late, r.lateGain, p.late_gain * core->measureLate, frames);
        runEQ(r.earlyEQ, r.ez1, r.ez2, p.early_eq, FERAL_BUS_EQ_BANDS, y, frames);
        rampGain(y, r.earlyGain, p.early_gain * core->measureEarly, frames);
        core->lateSources[in] = late;
    }
}

inline void cpuRelax() {
#if defined(__aarch64__) || defined(__arm64__)
    __asm__ __volatile__("yield");
#elif defined(__x86_64__) || defined(__i386__)
    __builtin_ia32_pause();
#endif
}

/// Plays outputs [first, last): their taps, then each output's processing. Each output touches only
/// its own voices, runtime and alignment line, so different outputs can run on different threads.
/// Returns the voices still playing.
uint32_t renderOutputs(feral_core *core, const RenderJob &job, int first, int last) {
    const int frames = job.frames, lines = job.lines;
    const uint32_t block = job.block;
    const RenderState *next = job.next;
    const feral_motion_params &motion = *job.motion;
    uint32_t active = 0;
    for (int out = first; out < last; ++out) {
        float *y = job.outputs[out];
        if (!y) continue;
        std::fill(y, y + frames, 0.0f);
        if (out >= core->voiceOutputs && !(next && out < next->outputs)) continue;

        Voice *vs = core->outputVoices(out);
        int count = out < core->voiceOutputs ? core->voiceCount[out] : 0;
        int kept = 0;
        for (int i = 0; i < count; ++i) {
            Voice &v = vs[i];
            float g0, g1;
            v.advanceGain(frames, g0, g1);
            if (v.kind == FERAL_TAP_GAIN) {
                if (const float *x = v.input < lines ? core->inputSources[v.input] : nullptr) {
                    if (g0 == g1) accumulate(y, x, g1, frames);
                    else accumulateRamp(y, x, g0, g1, frames);
                }
            } else if (v.kind == kTapBus) {
                if (const float *x = v.input < core->busesSet ? core->busSignals[v.input] : nullptr) {
                    if (g0 == g1) accumulate(y, x, g1, frames);
                    else accumulateRamp(y, x, g0, g1, frames);
                }
            } else {
                const DelayPlan plan = advance(v.delay, motion, frames);
                if (v.input < lines) core->inputLine(v.input).accumulate(block, frames, plan, g0, g1, y);
            }
            // A voice whose tap is gone stays until it has faded out.
            if (v.live || v.gain != 0.0f) vs[kept++] = v;
        }
        if (out < core->voiceOutputs) core->voiceCount[out] = kept;
        active += static_cast<uint32_t>(kept);

        const bool inState = next && out < next->outputs;
        processOutput(core, out, inState ? next->outputParams[out] : kPlain, inState ? next->limiterRelease[out] : 0,
                      motion, block, y, frames);
    }
    return active;
}

/// Moves the reflections to a new state's: matched by (input, reflection), each takes its new gain
/// over the state's fade (or one buffer) and glides or crossfades to its new delay; one that was
/// silent starts at its delay. Audio thread.
void mergeReflections(feral_core *core, const RenderState *next) {
    const int fade = next->fadeFrames;
    const bool any = !next->reflections.empty();
    for (int in = 0; in < FERAL_MAX_CHANNELS; ++in) {
        const Reflections *r = any && in < next->inputs ? &next->reflections[static_cast<size_t>(in)] : nullptr;
        for (int k = 0; k < FERAL_MAX_REFLECTIONS; ++k) {
            ReflectionVoice &v = core->reflectionVoices[static_cast<size_t>(in) * FERAL_MAX_REFLECTIONS + k];
            const bool on = r && k < r->count;
            const float target = on ? r->gain[k] : 0.0f;
            if (v.gain == 0 && v.target == 0) {
                if (target == 0) continue;
                v.delay.reset(r->delay[k]);
            } else if (on) {
                v.delay.target = r->delay[k];
            }
            v.target = target;
            v.fadeLeft = std::max(v.fadeLeft, fade);
        }
    }
}

/// y[m] += g(m) * x[m - d(m)] with linear interpolation, the gain and delay moving linearly over the
/// block: cheaper than the cubic reads of the direct sound, and enough for reflections, which the
/// wall filter dulls anyway.
void readLinear(const DelayLine &line, uint32_t block, int frames, double d0, double d1, float g0, float g1, float *y) {
    const float inv = 1.0f / static_cast<float>(frames);
    const float gstep = (g1 - g0) * inv;
    if (d0 == d1) {
        const double whole = std::floor(d0);
        const auto k = static_cast<uint32_t>(whole);
        const float f = static_cast<float>(d0 - whole);
        const uint32_t oldest = (block - k - 1) & line.mask;
        if (oldest + static_cast<uint32_t>(frames) + 1 <= line.mask + 1) {
            const float *x = line.data + oldest + 1; // x[m] is the input k samples before block sample m
            for (int m = 0; m < frames; ++m) y[m] += (g0 + gstep * static_cast<float>(m + 1)) * ((1 - f) * x[m] + f * x[m - 1]);
            return;
        }
    }
    const double dstep = (d1 - d0) / frames;
    for (int m = 0; m < frames; ++m) {
        const double d = d0 + dstep * (m + 1);
        const double whole = std::floor(d);
        const auto k = static_cast<uint32_t>(whole);
        const float f = static_cast<float>(d - whole);
        const uint32_t i = block + static_cast<uint32_t>(m) - k;
        y[m] += (g0 + gstep * static_cast<float>(m + 1)) * ((1 - f) * line.at(i) + f * line.at(i - 1));
    }
}

/// One chunk of the reverb phase: a room (chunks below FERAL_MAX_ROOMS) or a run of inputs'
/// reflections. Each writes only its own buses, runtime and lines. Audio thread or a worker.
void reverbChunk(feral_core *core, const RenderJob &job, int chunk) {
    const RenderState *next = job.next;
    const int frames = job.frames, lines = job.lines;
    bool alive = false;
    if (chunk < FERAL_MAX_ROOMS) {
        const int r = chunk;
        feral::RoomRuntime &room = *core->rooms[r];
        const bool on = next && next->rooms[static_cast<size_t>(r)].on;
        feral::RoomRuntime &solo = *core->soloRooms[r];
        if (!on) {
            room.stop();
            if (solo.running) solo.stop();
            for (int j = 0; j < FERAL_ROOM_LINES; ++j) {
                core->busSignals[roomBus(r, j)] = nullptr;
                core->soloBusSignals[roomBus(r, j)] = nullptr;
            }
            std::fill(core->roomSendNow[r], core->roomSendNow[r] + FERAL_MAX_CHANNELS, 0.0f);
            return;
        }
        // The sends, summed (and the soloed inputs' sends alone, for the solo's tail).
        const bool soloing = core->soloAny;
        float *x = core->roomInput + static_cast<size_t>(r) * FERAL_MAX_FRAMES;
        float *xs = core->soloRoomInput + static_cast<size_t>(r) * FERAL_MAX_FRAMES;
        std::fill(x, x + frames, 0.0f);
        if (soloing) std::fill(xs, xs + frames, 0.0f);
        float *now = core->roomSendNow[r];
        // Sends straight into a line (room mics in a unitary room): cleared only when there are any.
        float *lineBase = core->roomLineInput + static_cast<size_t>(r) * FERAL_ROOM_LINES * FERAL_MAX_FRAMES;
        bool anyLine = false;
        for (int in = 0; in < lines && in < next->inputs; ++in) {
            if (next->roomSendLine[static_cast<size_t>(r) * next->inputs + in] >= 0) { anyLine = true; break; }
        }
        float *lineIn[FERAL_ROOM_LINES] = {};
        if (anyLine) {
            for (int j = 0; j < FERAL_ROOM_LINES; ++j) {
                lineIn[j] = lineBase + static_cast<size_t>(j) * FERAL_MAX_FRAMES;
                std::fill(lineIn[j], lineIn[j] + frames, 0.0f);
            }
        }
        for (int in = 0; in < lines; ++in) {
            const float target = in < next->inputs ? next->roomSend[static_cast<size_t>(r) * next->inputs + in] : 0.0f;
            const float g0 = now[in];
            now[in] = target;
            if (g0 == 0 && target == 0) continue;
            const int toLine = in < next->inputs ? next->roomSendLine[static_cast<size_t>(r) * next->inputs + in] : -1;
            // A delayed send (shaping zones) reads the input's delay line, gliding to a new delay by
            // at most a tenth of the block each block.
            double &dNow = core->roomDelayNow[r][in];
            const double maxDelay = std::min<double>(core->sampleRate, core->lineMask - FERAL_MAX_FRAMES - 4);
            const double dTarget = toLine >= 0 || in >= next->inputs
                ? 0.0 : std::clamp<double>(next->roomSendDelay[static_cast<size_t>(r) * next->inputs + in], 0, maxDelay);
            const double d0 = dNow, step = 0.1 * frames;
            const double d1 = std::fabs(dTarget - d0) <= step ? dTarget : d0 + (dTarget > d0 ? step : -step);
            dNow = d1;
            if (d0 > 0 || d1 > 0) {
                const DelayLine line = core->inputLine(in);
                line.accumulate(job.block, frames, d0, d1, g0, target, x);
                if (soloing && core->soloNow[in]) line.accumulate(job.block, frames, d0, d1, g0, target, xs);
                continue;
            }
            if (const float *src = core->lateSources[in]) {
                float *dst = toLine >= 0 ? lineIn[toLine] : x;
                if (g0 == target) accumulate(dst, src, target, frames);
                else accumulateRamp(dst, src, g0, target, frames);
                if (toLine >= 0) continue;
                if (soloing && core->soloNow[in]) {
                    if (g0 == target) accumulate(xs, src, target, frames);
                    else accumulateRamp(xs, src, g0, target, frames);
                }
            }
        }
        if (soloing) {
            float *so[FERAL_ROOM_LINES];
            for (int j = 0; j < FERAL_ROOM_LINES; ++j) {
                const int bus = roomBus(r, j);
                so[j] = core->soloBusScratch + static_cast<size_t>(bus) * frames;
                core->soloBusSignals[bus] = so[j];
            }
            solo.process(next->rooms[static_cast<size_t>(r)], xs, so, frames);
        } else if (solo.running) {
            solo.stop();
            for (int j = 0; j < FERAL_ROOM_LINES; ++j) core->soloBusSignals[roomBus(r, j)] = nullptr;
        }
        for (int in = lines; in < FERAL_MAX_CHANNELS; ++in) now[in] = 0;
        float *out[FERAL_ROOM_LINES];
        for (int j = 0; j < FERAL_ROOM_LINES; ++j) {
            const int bus = roomBus(r, j);
            out[j] = core->busScratch + static_cast<size_t>(bus) * frames;
            core->busSignals[bus] = out[j];
        }
        room.process(next->rooms[static_cast<size_t>(r)], x, out, frames, anyLine ? lineIn : nullptr);
        alive = true;
    } else {
        const int first = (chunk - FERAL_MAX_ROOMS) * WorkerPool::kChunkInputs;
        const int last = std::min(lines, first + WorkerPool::kChunkInputs);
        const bool any = next && !next->reflections.empty();
        const int length = static_cast<int>(core->lineMask + 1);
        for (int in = first; in < last; ++in) {
            const Reflections *set = any && in < next->inputs ? &next->reflections[static_cast<size_t>(in)] : nullptr;
            ReflectionVoice *vs = core->reflectionVoices + static_cast<size_t>(in) * FERAL_MAX_REFLECTIONS;
            bool sounding = set && set->count > 0;
            for (int k = 0; k < FERAL_MAX_REFLECTIONS && !sounding; ++k) sounding = vs[k].gain != 0 || vs[k].target != 0;
            DelayLine line = core->reflectionLine(in);
            if (!sounding) {
                for (int k = 0; k < FERAL_MAX_REFLECTIONS; ++k) core->busSignals[reflectionBus(in, k)] = nullptr;
                // Silence into the line until nothing of the old signal is left in it.
                if (core->reflectionDirty[in] > 0) {
                    line.write(job.block, nullptr, frames);
                    core->reflectionDirty[in] = std::max(0, core->reflectionDirty[in] - frames);
                    alive = true;
                }
                continue;
            }
            alive = true;
            // The input through the wall filter, into its reflection line.
            float *y = core->reflectionScratch + static_cast<size_t>(in) * FERAL_MAX_FRAMES;
            if (const float *src = core->inputSources[in]) std::copy(src, src + frames, y);
            else std::fill(y, y + frames, 0.0f);
            ReflectionFilter &f = core->reflectionFilter[in];
            static constexpr feral_biquad flat[FERAL_REFLECTION_FILTER] = {{1, 0, 0, 0, 0}, {1, 0, 0, 0, 0}};
            runEQ(f.now, f.z1, f.z2, set ? set->filter : flat, FERAL_REFLECTION_FILTER, y, frames);
            line.write(job.block, y, frames);
            core->reflectionDirty[in] = length;
            // Each reflection: one read of the line at its delay and gain.
            for (int k = 0; k < FERAL_MAX_REFLECTIONS; ++k) {
                ReflectionVoice &v = vs[k];
                const int bus = reflectionBus(in, k);
                if (v.gain == 0 && v.target == 0) {
                    core->busSignals[bus] = nullptr;
                    continue;
                }
                // A reflection that has to come later (its source moved away from the listener or
                // behind the speakers, or its room came back) jumps there and rises back from
                // silence over 2 ms: gliding or crossfading would keep playing the shorter delay for a
                // while, early. Getting earlier glides as usual.
                if (v.delay.target - v.delay.current > 0.001 * core->sampleRate) {
                    v.delay.reset(v.delay.target);
                    v.gain = 0;
                    v.fadeLeft = std::max(v.fadeLeft, static_cast<int>(0.002 * core->sampleRate));
                }
                const float g0 = v.gain;
                if (v.fadeLeft > frames) {
                    v.gain += (v.target - v.gain) * static_cast<float>(frames) / static_cast<float>(v.fadeLeft);
                    v.fadeLeft -= frames;
                } else {
                    v.gain = v.target;
                    v.fadeLeft = 0;
                }
                const DelayPlan plan = advance(v.delay, *job.motion, frames);
                float *b = core->busScratch + static_cast<size_t>(bus) * frames;
                std::fill(b, b + frames, 0.0f);
                if (plan.crossfading) {
                    readLinear(line, job.block, frames, plan.from, plan.from, g0 * (1 - plan.w0), v.gain * (1 - plan.w1), b);
                    readLinear(line, job.block, frames, plan.d0, plan.d1, g0 * plan.w0, v.gain * plan.w1, b);
                } else {
                    readLinear(line, job.block, frames, plan.d0, plan.d1, g0, v.gain, b);
                }
                core->busSignals[bus] = b;
            }
        }
    }
    if (alive) core->reverbAlive.fetch_add(1, std::memory_order_relaxed);
}

/// Takes chunks from the current ticket and plays them, until none are left.
void runChunks(feral_core *core) {
    WorkerPool &p = *core->pool;
    for (;;) {
        const uint64_t t = p.ticket.fetch_add(1, std::memory_order_acq_rel);
        const auto chunk = static_cast<uint32_t>(t), chunks = static_cast<uint32_t>(t >> 32);
        if (chunk >= chunks) return;
        const RenderJob &job = p.job;
        if (job.phase == kPhaseReverb) {
            reverbChunk(core, job, static_cast<int>(chunk));
        } else {
            const int first = static_cast<int>(chunk) * WorkerPool::kChunkOutputs;
            const int last = std::min(job.rendered, first + WorkerPool::kChunkOutputs);
            const uint32_t active = renderOutputs(core, job, first, last);
            p.active.fetch_add(active, std::memory_order_relaxed);
        }
        p.chunksDone.fetch_add(1, std::memory_order_release);
    }
}

#ifdef __APPLE__
/// Makes the calling thread a real-time thread, as Core Audio's own is, so it can join the device's
/// workgroup.
void makeRealtime(double sampleRate) {
    mach_timebase_info_data_t tb;
    mach_timebase_info(&tb);
    const double ticksPerSecond = 1e9 * tb.denom / tb.numer;
    const double period = 256.0 / sampleRate; // a typical live buffer
    thread_time_constraint_policy_data_t policy;
    policy.period = static_cast<uint32_t>(period * ticksPerSecond);
    policy.computation = static_cast<uint32_t>(period * 0.5 * ticksPerSecond);
    policy.constraint = static_cast<uint32_t>(period * ticksPerSecond);
    policy.preemptible = 1;
    thread_policy_set(mach_thread_self(), THREAD_TIME_CONSTRAINT_POLICY, reinterpret_cast<thread_policy_t>(&policy),
                      THREAD_TIME_CONSTRAINT_POLICY_COUNT);
}
#endif

/// A worker: waits for a block, then takes chunks like the audio thread does.
void workerMain(feral_core *core) {
    WorkerPool &p = *core->pool;
#ifdef __APPLE__
    makeRealtime(core->sampleRate);
    os_workgroup_t joined = nullptr;
    os_workgroup_join_token_s token{};
    uint32_t joinedSeq = 0;
#endif
    uint32_t seen = p.generation.load(std::memory_order_acquire);
    while (!p.quit.load(std::memory_order_acquire)) {
#ifdef __APPLE__
        // Follow the device's workgroup (it changes when the device is reopened).
        if (const uint32_t seq = p.workgroupSeq.load(std::memory_order_acquire); seq != joinedSeq) {
            if (joined) os_workgroup_leave(joined, &token);
            joined = p.workgroup.load(std::memory_order_acquire);
            if (joined && os_workgroup_join(joined, &token) != 0) joined = nullptr;
            joinedSeq = seq;
        }
#endif
        p.generation.wait(seen, std::memory_order_acquire);
        seen = p.generation.load(std::memory_order_acquire);
        if (p.quit.load(std::memory_order_acquire)) break;
        runChunks(core);
    }
#ifdef __APPLE__
    if (joined) os_workgroup_leave(joined, &token);
#endif
}

/// The monitor's two outputs, written over whatever the render left there (nothing, when they are
/// not speakers): PFL in stereo, or the binaural render of the speakers or the solo.
void renderMonitor(feral_core *core, float *const *outputs, int rendered, int frames, uint32_t block, int lines) {
    const feral_monitor *m = core->monitorLatest.load(std::memory_order_acquire);
    if (!m) return;
    if (m->sequence != core->monitorSeen) {
        core->monitorSeen = m->sequence;
        core->monitorAcknowledged.store(m->sequence, std::memory_order_release);
    }
    float *left = m->left >= 0 && m->left < rendered ? outputs[m->left] : nullptr;
    float *right = m->right >= 0 && m->right < rendered ? outputs[m->right] : nullptr;
    if (!left && !right) {
        core->binauralRunning = false;
        return;
    }

    bool pfl = false, solo = false;
    for (int in = 0; in < lines; ++in) {
        if (core->pflLeft[in].load(std::memory_order_relaxed) != 0 || core->pflRight[in].load(std::memory_order_relaxed) != 0)
            pfl = true;
        if (core->soloNow[in]) solo = true;
    }
    if (pfl) {
        // Straight from the inputs (after their processing), no binaural render and no latency.
        if (left) std::fill(left, left + frames, 0.0f);
        if (right) std::fill(right, right + frames, 0.0f);
        for (int in = 0; in < lines; ++in) {
            // A dual-band input is heard from before its split (the room sends' copy), so its low
            // band isn't turned down.
            const float *x = core->inputRuntime[in].dualOn && core->lateSources[in] ? core->lateSources[in]
                                                                                   : core->inputSources[in];
            if (!x) continue;
            const float gl = core->pflLeft[in].load(std::memory_order_relaxed) * m->gain;
            const float gr = core->pflRight[in].load(std::memory_order_relaxed) * m->gain;
            if (left && gl != 0) accumulate(left, x, gl, frames);
            if (right && gr != 0) accumulate(right, x, gr, frames);
        }
        core->binauralRunning = false;
        return;
    }

    feral::BinauralRuntime &b = *core->binaural;
    const int n = std::min(static_cast<int>(m->speakers.size()), b.maxSpeakers);
    if (!core->binauralRunning) {
        b.reset(n);
        core->binauralRunning = true;
    }
    for (int k = 0; k < n; ++k) {
        const int out = m->speakers[static_cast<size_t>(k)].output;
        const float *feed = out < rendered ? outputs[out] : nullptr;
        if (feed && solo) {
            // Only the soloed inputs, through this speaker's taps as they are now (before the
            // speaker's own processing).
            float *y = b.feed(k);
            std::fill(y, y + frames, 0.0f);
            const Voice *vs = core->outputVoices(out);
            const int count = out < core->voiceOutputs ? core->voiceCount[out] : 0;
            for (int i = 0; i < count; ++i) {
                const Voice &v = vs[i];
                if (v.gain == 0.0f) continue;
                if (v.kind == kTapBus) {
                    // The reverb: a room's line from the solo's own tail, or a soloed input's reflection.
                    const float *x = nullptr;
                    if (v.input < kRoomBuses) {
                        if (core->soloBusesSet) x = core->soloBusSignals[v.input];
                    } else if (v.input < core->busesSet) {
                        const int in = (v.input - kRoomBuses) / FERAL_MAX_REFLECTIONS;
                        if (in < lines && core->soloNow[in]) x = core->busSignals[v.input];
                    }
                    if (x) accumulate(y, x, v.gain, frames);
                    continue;
                }
                if (v.input >= lines || !core->soloNow[v.input]) continue;
                if (v.kind == FERAL_TAP_GAIN) {
                    if (const float *x = core->inputSources[v.input]) accumulate(y, x, v.gain, frames);
                } else {
                    core->inputLine(v.input).accumulate(block, frames, v.delay.current, v.delay.current, v.gain, v.gain, y);
                }
            }
            feed = y;
        }
        core->monitorSignals[k] = feed;
    }
    b.follow(*m);
    b.process(*m, core->monitorSignals, frames, left, right);
}

// The virtual venue, before the inputs are processed: picks up a new venue, keeps the performers'
// raw inputs, and works out what each mic hears this block (venueReplace then stands in for the
// mics' inputs).
void venueBeforeInputs(feral_core *core, const float *const *inputs, int num_inputs, const float *test, int frames) {
    feral_venue *v = core->venueLatest.load(std::memory_order_acquire);
    if (v != core->venue) {
        core->venue = v;
        if (v) core->venueAcknowledged.store(v->sequence, std::memory_order_release);
    }
    std::fill(core->venueReplace, core->venueReplace + FERAL_MAX_CHANNELS, nullptr);
    const bool on = v && !v->mics.empty();
    core->venueMics.store(on ? static_cast<int>(v->mics.size()) : 0, std::memory_order_relaxed);
    if (!on) {
        if (core->venueRunning) core->venueRoom->stop();
        core->venueRunning = false;
        return;
    }
    if (!core->venueRunning) {
        // Nothing older than now was kept for this run: it reads as silence.
        core->venueStart = core->venueClock;
        core->venueRunning = true;
    }
    const uint64_t now = core->venueClock, start = core->venueStart;
    const uint32_t mask = core->venueMask;
    for (int in : v->performers) {
        const float *x = in == 0 && test ? test : (in < num_inputs ? inputs[in] : nullptr);
        float *ring = core->venueInputRing(in);
        for (int n = 0; n < frames; ++n) ring[(now + static_cast<uint64_t>(n)) & mask] = x ? x[n] : 0.0f;
    }
    // Adds gain times a ring, delay samples ago, to y: only samples written since the venue started.
    auto add = [&](float *y, const float *ring, uint64_t delay, float gain) {
        const uint64_t first = start + delay; // the first time whose delayed sample was written
        const int n0 = first <= now ? 0 : static_cast<int>(std::min<uint64_t>(first - now, static_cast<uint64_t>(frames)));
        for (int n = n0; n < frames; ++n) y[n] += gain * ring[(now + static_cast<uint64_t>(n) - delay) & mask];
    };
    // The speakers are heard a buffer late, like a real interface's round trip (which adds more):
    // their output for this block is not rendered yet.
    const uint64_t late = static_cast<uint64_t>(frames);

    const bool roomOn = v->room.on != 0;
    if (roomOn) {
        float *x = core->venueRoomIn;
        std::fill(x, x + frames, 0.0f);
        for (int out : v->speakers) add(x, core->venueOutputRing(out), late, v->roomSpeakerGain);
        for (int in : v->performers) add(x, core->venueInputRing(in), 0, v->roomPerformerGain);
        float *lines[FERAL_ROOM_LINES];
        for (int j = 0; j < FERAL_ROOM_LINES; ++j) lines[j] = core->venueRoomLines + static_cast<size_t>(j) * FERAL_MAX_FRAMES;
        core->venueRoom->process(v->room, x, lines, frames);
    } else {
        core->venueRoom->stop();
    }
    for (size_t m = 0; m < v->mics.size(); ++m) {
        const feral_venue::Mic &mic = v->mics[m];
        float *y = core->venueMicSignals + m * FERAL_MAX_FRAMES;
        std::fill(y, y + frames, 0.0f);
        for (const auto &p : mic.speakers) add(y, core->venueOutputRing(p.channel), p.delay + late, p.gain);
        for (const auto &p : mic.performers) add(y, core->venueInputRing(p.channel), p.delay, p.gain);
        if (roomOn) {
            // Each mic its own line (7 is prime to the line count, so neighbours differ).
            const float *line = core->venueRoomLines + static_cast<size_t>((m * 7 + 3) % FERAL_ROOM_LINES) * FERAL_MAX_FRAMES;
            for (int n = 0; n < frames; ++n) y[n] += v->roomMicGain * line[n];
        }
        // A simulated mic clips at +12 dBFS, so a loop that feeds back stays loud but finite.
        for (int n = 0; n < frames; ++n) y[n] = std::clamp(y[n], -4.0f, 4.0f);
        core->venueReplace[mic.input] = y;
    }
}

// The virtual venue, once the outputs are final: keeps the speakers' outputs for the mics.
void venueAfterOutputs(feral_core *core, float *const *outputs, int rendered, int frames) {
    if (core->venueRunning && core->venue) {
        const uint64_t now = core->venueClock;
        const uint32_t mask = core->venueMask;
        for (int out : core->venue->speakers) {
            const float *x = out < rendered ? outputs[out] : nullptr;
            float *ring = core->venueOutputRing(out);
            for (int n = 0; n < frames; ++n) ring[(now + static_cast<uint64_t>(n)) & mask] = x ? x[n] : 0.0f;
        }
    }
    core->venueClock += static_cast<uint64_t>(frames);
}

void renderBlock(feral_core *core, const float *const *inputs, int num_inputs, float *const *outputs,
                 int num_outputs, int frames) {
    RenderState *previous = core->current;
    RenderState *next = core->latest.load(std::memory_order_acquire);
    if (next != previous) {
        if (next) {
            mergeState(core, next);
            mergeReflections(core, next);
        }
        core->current = next;
        if (next) core->acknowledged.store(next->sequence, std::memory_order_release);
        core->stateSwaps.fetch_add(1, std::memory_order_relaxed);
    }

    core->inBlock.store(true);
    const float *test = generateTestSignal(core, frames);
    venueBeforeInputs(core, inputs, num_inputs, test, frames);
    auto input = [&](int in) -> const float * {
        if (core->venueReplace[in]) return core->venueReplace[in];
        if (in == 0 && test) return test;
        return in < num_inputs ? inputs[in] : nullptr;
    };

    // Every input runs its EQ and compressor, then goes into its delay line, so a tap can read the
    // sample that just arrived.
    const uint32_t block = core->writeIndex;
    const int lines = std::min(FERAL_MAX_CHANNELS, std::max(num_inputs, test ? 1 : 0));
    for (int in = 0; in < lines; ++in) core->rawInputs[in] = input(in);

    // A measurement: record its inputs as they arrived, then play its signal in place of its input
    // and silence the inputs it mutes.
    feral_measure *measure = core->measureLatest.load();
    core->measureHeld.store(measure);
    const bool measuring = measure && !measure->done.load(std::memory_order_acquire);
    int measureAt = 0, measureFrames = 0;
    core->measureEarly = core->measureLate = 1;
    if (measuring) {
        measureAt = measure->position.load(std::memory_order_relaxed);
        measureFrames = std::max(0, std::min(frames, measure->recordFrames - measureAt));
        for (size_t slot = 0; slot < measure->recordInputs.size(); ++slot) {
            const int in = measure->recordInputs[slot];
            const float *src = in < lines ? core->rawInputs[in] : nullptr;
            float *dst = measure->recordings[slot].data() + measureAt;
            if (src) std::copy(src, src + measureFrames, dst);
            else std::fill(dst, dst + measureFrames, 0.0f);
        }
        const int signalFrames = static_cast<int>(measure->signal.size());
        for (int n = 0; n < frames; ++n) {
            const int k = measureAt + n;
            measure->chunk[static_cast<size_t>(n)] = k < signalFrames ? measure->signal[static_cast<size_t>(k)] : 0.0f;
        }
        for (int in = 0; in < lines; ++in) {
            if (in == measure->playInput) core->rawInputs[in] = measure->chunk.data();
            else if (measure->muted[in]) core->rawInputs[in] = nullptr;
        }
        core->measureEarly = measure->early;
        core->measureLate = measure->late;
    }
    const feral_motion_params &motion = next ? next->motion : kStill;
    processInputs(core, next, core->rawInputs, lines, frames, block, motion);
    core->preLinesUsed = std::max(core->preLinesUsed, lines);
    auto source = [&](int in) -> const float * { return in < lines ? core->inputSources[in] : nullptr; };

    // The analysis tap.
    if (const int a = core->analysisInput.load(std::memory_order_relaxed); a >= 0) {
        if (a != core->analysisLast) {
            core->analysisLast = a;
            core->analysisWritten.store(0, std::memory_order_release);
        }
        const float *pre = a < lines ? core->rawInputs[a] : nullptr, *post = source(a);
        const uint64_t w = core->analysisWritten.load(std::memory_order_relaxed);
        for (int n = 0; n < frames; ++n) {
            const size_t i = static_cast<size_t>((w + static_cast<uint64_t>(n)) & (FERAL_ANALYSIS_FRAMES - 1));
            core->analysisPre[i].store(pre ? pre[n] : 0.0f, std::memory_order_relaxed);
            core->analysisPost[i].store(post ? post[n] : 0.0f, std::memory_order_relaxed);
        }
        core->analysisWritten.store(w + static_cast<uint64_t>(frames), std::memory_order_release);
    } else {
        core->analysisLast = -1;
    }
    // The timecode tap.
    if (const int tc = core->timecodeInput.load(std::memory_order_relaxed); tc >= 0) {
        const float *raw = tc < lines ? core->rawInputs[tc] : nullptr;
        const uint64_t w = core->timecodeWritten.load(std::memory_order_relaxed);
        for (int n = 0; n < frames; ++n) {
            core->timecodeRing[static_cast<size_t>((w + static_cast<uint64_t>(n)) & (FERAL_TIMECODE_FRAMES - 1))].store(
                raw ? raw[n] : 0.0f, std::memory_order_relaxed);
        }
        core->timecodeWritten.store(w + static_cast<uint64_t>(frames), std::memory_order_release);
    }
    for (int in = 0; in < lines; ++in) core->inputLine(in).write(block, source(in), frames);
    core->inputLinesUsed = std::max(core->inputLinesUsed, lines);

    const int rendered = std::min(num_outputs, FERAL_MAX_CHANNELS);
    WorkerPool *pool = core->pool;

    // This block's solo (only heard on the monitor), read once.
    core->soloAny = false;
    for (int in = 0; in < lines; ++in) {
        core->soloNow[in] = core->solo[in].load(std::memory_order_relaxed) != 0;
        core->soloAny = core->soloAny || core->soloNow[in];
    }
    core->soloAny = core->soloAny && core->monitorLatest.load(std::memory_order_acquire) != nullptr;

    // The reverb: rooms and reflections into their buses, before the outputs that play them. Shared
    // with the workers like the outputs are (rooms first, then runs of inputs).
    if ((next && next->reverb) || core->reverbRunning) {
        const RenderJob reverb{kPhaseReverb, outputs, frames, block, lines, next, &motion, rendered};
        core->busesSet = kRoomBuses + lines * FERAL_MAX_REFLECTIONS;
        core->reverbAlive.store(0, std::memory_order_relaxed);
        const int chunks = FERAL_MAX_ROOMS + (lines + WorkerPool::kChunkInputs - 1) / WorkerPool::kChunkInputs;
        if (pool) {
            pool->job = reverb;
            pool->chunksDone.store(0, std::memory_order_relaxed);
            pool->ticket.store(static_cast<uint64_t>(chunks) << 32, std::memory_order_release);
            pool->generation.fetch_add(1, std::memory_order_release);
            pool->generation.notify_all();
            runChunks(core);
            while (pool->chunksDone.load(std::memory_order_acquire) < chunks) cpuRelax();
        } else {
            for (int c = 0; c < chunks; ++c) reverbChunk(core, reverb, c);
        }
        core->reverbRunning = core->reverbAlive.load(std::memory_order_relaxed) > 0;
        core->soloBusesSet = core->soloAny;
        for (int in = lines; in < FERAL_MAX_CHANNELS && in < core->reflectionLinesUsed; ++in) core->reflectionDirty[in] = 0;
        core->reflectionLinesUsed = std::max(core->reflectionLinesUsed, lines);
    } else {
        core->busesSet = 0;
        core->soloBusesSet = false;
    }

    const RenderJob job{kPhaseOutputs, outputs, frames, block, lines, next, &motion, rendered};
    uint32_t active = 0;
    const int chunks = (rendered + WorkerPool::kChunkOutputs - 1) / WorkerPool::kChunkOutputs;
    if (pool && chunks > 1) {
        // Hand the outputs out in chunks; the audio thread takes chunks too and then waits only for
        // the ones a worker has already started.
        pool->job = job;
        pool->chunksDone.store(0, std::memory_order_relaxed);
        pool->active.store(0, std::memory_order_relaxed);
        pool->ticket.store(static_cast<uint64_t>(chunks) << 32, std::memory_order_release);
        pool->generation.fetch_add(1, std::memory_order_release);
        pool->generation.notify_all();
        runChunks(core);
        while (pool->chunksDone.load(std::memory_order_acquire) < chunks) cpuRelax();
        active = pool->active.load(std::memory_order_relaxed);
    } else {
        active = renderOutputs(core, job, 0, rendered);
    }
    // The highest output whose alignment line was written.
    for (int out = rendered - 1; out >= 0; --out) {
        if (outputs[out] && (out < core->voiceOutputs || (next && out < next->outputs))) {
            core->outputLinesUsed = std::max(core->outputLinesUsed, out + 1);
            break;
        }
    }
    if (measuring) {
        const int play = measure->playOutput;
        if (measure->quiet) {
            for (int out = 0; out < rendered; ++out)
                if (outputs[out]) std::fill(outputs[out], outputs[out] + frames, 0.0f);
        }
        if (play >= 0 && play < rendered && outputs[play]) {
            const float *x = measure->chunk.data();
            for (int n = 0; n < frames; ++n) outputs[play][n] += x[n];
        }
        measure->position.store(measureAt + measureFrames, std::memory_order_release);
        if (measureAt + measureFrames >= measure->recordFrames) measure->done.store(1, std::memory_order_release);
    }
    renderMonitor(core, outputs, rendered, frames, block, lines);
    venueAfterOutputs(core, outputs, rendered, frames);
    core->writeIndex = block + static_cast<uint32_t>(frames);
    core->activeTaps.store(active, std::memory_order_relaxed);

    // Meters: the inputs as they arrived (the test signal in place of input 1), the outputs as the
    // device gets them. Channels no longer there fall to silence (every channel metered since the
    // audio started keeps being metered).
    const float a = 1.0f - static_cast<float>(std::exp(-frames / (0.3 * core->sampleRate)));
    const int inputsMetered = std::max(num_inputs, test ? 1 : 0);
    for (int in = 0; in < std::max(inputsMetered, core->meteredInputs); ++in) {
        meterBlock(in < inputsMetered ? input(in) : nullptr, frames, a, core->inputPowerState[in], core->inputPeak[in],
                   core->inputPower[in]);
    }
    core->meteredInputs = std::max(core->meteredInputs, inputsMetered);
    for (int out = 0; out < std::max(rendered, core->meteredOutputs); ++out) {
        meterBlock(out < rendered ? outputs[out] : nullptr, frames, a, core->outputPowerState[out], core->outputPeak[out],
                   core->outputPower[out]);
    }
    core->meteredOutputs = std::max(core->meteredOutputs, rendered);
    core->blocksDone.fetch_add(1);
    core->inBlock.store(false);
}

}

extern "C" {

void feral_core_render(feral_core *core, const float *const *inputs, int num_inputs,
                       float *const *outputs, int num_outputs, int frames) {
    using clock = std::chrono::steady_clock;
    const auto started = clock::now();
    if (frames <= 0) return;
    num_inputs = std::clamp(num_inputs, 0, FERAL_MAX_CHANNELS);
    num_outputs = std::clamp(num_outputs, 0, FERAL_MAX_CHANNELS);

    // Longer buffers than the core's blocks are rendered in pieces.
    for (int done = 0; done < frames;) {
        const int n = std::min(FERAL_MAX_FRAMES, frames - done);
        if (done == 0 && n == frames) {
            renderBlock(core, inputs, num_inputs, outputs, num_outputs, n);
        } else {
            for (int i = 0; i < num_inputs; ++i) core->inputPointers[i] = inputs[i] ? inputs[i] + done : nullptr;
            for (int o = 0; o < num_outputs; ++o) core->outputPointers[o] = outputs[o] ? outputs[o] + done : nullptr;
            renderBlock(core, core->inputPointers, num_inputs, core->outputPointers, num_outputs, n);
        }
        done += n;
    }

    const double elapsed = std::chrono::duration<double>(clock::now() - started).count();
    const float load = static_cast<float>(elapsed * core->sampleRate / frames);
    core->buffers.fetch_add(1, std::memory_order_relaxed);
    if (load > 0.8f) core->lateBuffers.fetch_add(1, std::memory_order_relaxed);
    if (load > core->maxLoad.load(std::memory_order_relaxed)) core->maxLoad.store(load, std::memory_order_relaxed);
}

void feral_core_get_stats(feral_core *core, feral_core_stats *stats, int reset_max_load) {
    stats->buffers = core->buffers.load(std::memory_order_relaxed);
    stats->late_buffers = core->lateBuffers.load(std::memory_order_relaxed);
    stats->state_swaps = core->stateSwaps.load(std::memory_order_relaxed);
    stats->current_state = core->acknowledged.load(std::memory_order_relaxed);
    stats->max_load = reset_max_load ? core->maxLoad.exchange(0, std::memory_order_relaxed)
                                     : core->maxLoad.load(std::memory_order_relaxed);
    stats->active_taps = core->activeTaps.load(std::memory_order_relaxed);
}

}
