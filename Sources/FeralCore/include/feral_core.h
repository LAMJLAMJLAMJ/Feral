// The render core's C API. Swift (and the Core Audio IOProc) use only this header, so Swift never
// needs C++ interop and nothing on the audio thread goes through Swift.
//
// Threads:
//   control thread   feral_state_*, feral_core_publish, feral_core_publish_gains, feral_core_collect,
//                    feral_monitor_*, feral_core_set_monitor, feral_venue_*, feral_core_set_venue,
//                    feral_core_audio_detached, and the geometry functions in feral_geometry.h
//   audio thread     feral_core_render (never allocates, locks or logs)
//   any thread       feral_core_get_stats, feral_core_live_states, feral_core_set_test_signal,
//                    feral_core_set_listen, feral_core_clear_listen,
//                    feral_core_read_meters (one reader at a time), feral_core_venue_mics
#ifndef FERAL_CORE_H
#define FERAL_CORE_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// The most inputs (sources) and outputs (speakers) the core is built for. v1 runs 128 by 128;
/// the headroom is for later versions.
#define FERAL_MAX_CHANNELS 256

/// The longest buffer rendered in one go, in frames. Longer buffers are rendered in pieces.
#define FERAL_MAX_FRAMES 4096

/// Each source's delay line holds this many seconds (at 48 kHz, a little more). Delays are clamped to it.
#define FERAL_MAX_DELAY_SECONDS 1.0

typedef struct feral_core feral_core;

/// Creates a core for a sample rate, with a delay line for every possible input and output.
feral_core *feral_core_create(double sample_rate);
void feral_core_destroy(feral_core *core);

/// Starts `count` render workers (0 to FERAL_MAX_WORKERS) that share the per-output work (taps,
/// delays and output processing) with the audio thread; the audio thread does whatever the workers
/// have not picked up, so a slow worker never loses audio. The result is the same, sample for sample,
/// with any number of workers. Call once, before rendering starts; returns how many were started.
int feral_core_start_workers(feral_core *core, int count);
#define FERAL_MAX_WORKERS 32

/// How many render workers are running.
int feral_core_workers(const feral_core *core);

/// macOS: the audio device's IOProc workgroup (an os_workgroup_t), which the workers join so they
/// run as real-time threads alongside the audio thread on the performance cores. The core retains
/// it. Null leaves the workers out of any workgroup. Ignored elsewhere.
void feral_core_set_workgroup(feral_core *core, void *workgroup);

/// The longest delay the core plays, in samples (FERAL_MAX_DELAY_SECONDS at the core's rate).
double feral_core_max_delay(const feral_core *core);

// ----- Render states ------------------------------------------------------------------------------
//
// A render state is everything the audio thread plays: for every output, its taps (an input at a
// gain, either straight or through the input's delay line), and the output's processing. The
// control thread builds one with feral_state_*, then hands it to feral_core_publish.
//
// A tap is identified by (input, output, kind). When a new state arrives the audio thread matches
// its taps to the ones playing, so nothing restarts:
//   - every gain moves to its new value over one buffer, or over the publish's fade time;
//   - a tap that is gone fades out the same way, and a new one fades in;
//   - a delay glides to its new value at a limited rate (a small pitch shift), or, if it jumps by
//     more than the jump threshold, crossfades from the old delay to the new one;
//   - output processing changes ramp or crossfade the same way (see feral_output_params).

typedef struct feral_state feral_state;

enum {
    FERAL_TAP_GAIN = 0,  ///< the input as it arrives, times a gain (VBAP, DBAP, routing)
    FERAL_TAP_DELAY = 1, ///< the input through its delay line, times a gain (Delay renderer)
};

/// How delays move when they change. Every field is in samples.
typedef struct feral_motion_params {
    /// The most a delay changes per sample while gliding: 0.005 moves it at most 5 samples every
    /// 1000, a pitch shift of 0.5 %.
    float glide_rate;
    /// A change larger than this crossfades from the old delay to the new one instead of gliding.
    float jump;
    /// The length of that crossfade.
    float crossfade;
} feral_motion_params;

/// The design's defaults at a sample rate: glide 0.5 %, jump 5 ms, crossfade 30 ms.
feral_motion_params feral_motion_defaults(double sample_rate);

/// One biquad section, normalised so a0 is 1:
/// y[n] = b0 x[n] + b1 x[n-1] + b2 x[n-2] - a1 y[n-1] - a2 y[n-2]. Design one with feral_biquad_design.
typedef struct feral_biquad {
    float b0, b1, b2, a1, a2;
} feral_biquad;

#define FERAL_EQ_BANDS 8

/// One output's processing, in order: alignment delay, EQ, gain (trim and polarity), limiter, mute.
typedef struct feral_output_params {
    /// The system layer's alignment delay in samples. Changes glide or crossfade like tap delays.
    float delay;
    /// The EQ bands; a band of {1, 0, 0, 0, 0} passes through. Coefficient changes interpolate over one buffer.
    feral_biquad eq[FERAL_EQ_BANDS];
    /// Trim times polarity, linear (a negative gain flips polarity). Ramps over one buffer.
    float gain;
    /// The limiter's threshold as a linear peak level; 0 turns it off. It has no look-ahead (so no
    /// latency): it reacts on the sample that goes over, and then lets go at the release rate.
    float limiter_threshold;
    /// How long the limiter takes to let go by 20 dB, in samples.
    float limiter_release;
    /// Non-zero mutes the output. Ramps over one buffer.
    int mute;
} feral_output_params;

/// The parameters of an output with no processing: no delay, flat, unity gain, no limiter, not muted.
feral_output_params feral_output_defaults(void);

#define FERAL_INPUT_EQ_BANDS 7

/// Bands of the multiband compressor, and the filter sections that split them: in order, the low
/// band's low-pass twice (a Linkwitz-Riley crossover) and an all-pass at the upper crossover (so the
/// bands add back up flat), the high-pass at the lower crossover twice, then the upper crossover's
/// low-pass twice (mid band) and high-pass twice (high band).
#define FERAL_COMP_BANDS 3
/// The most inputs one ring of links (feral_input_params.link) gates and compresses together.
#define FERAL_LINK_MAX 64
#define FERAL_CROSSOVER_SECTIONS 9

/// One band of the multiband compressor.
typedef struct feral_comp_band {
    float threshold; // linear; 0 leaves the band uncompressed
    float ratio;     // >= 1
    float attack;    // per-sample follower factors 0..1
    float release;
    float gain;      // linear, after the band's compressor
} feral_comp_band;

/// Filter sections on a gate's key (detector) signal: a high-pass and a low-pass.
#define FERAL_GATE_KEY_SECTIONS 2

/// EQ sections on each of a mic's two buses (feral_input_params.buses): L-Acoustics' calibration
/// uses 4 for flattening, 8 shared against feedback and 4 shared for the room presets.
#define FERAL_BUS_EQ_BANDS 16
/// A dual-band input's crossover: two low-pass sections, then two high-pass (Linkwitz-Riley).
#define FERAL_DUAL_SECTIONS 4

/// One input's processing before it reaches any tap or its delay line: delay, trim and polarity,
/// a gate or expander, EQ, then a compressor.
typedef struct feral_input_params {
    /// Delay in samples (to line a source up with its acoustic sound); changes glide or crossfade
    /// like every other delay (feral_motion_params).
    float delay;
    /// Trim times polarity, linear (-1 inverts); changes ramp over one buffer.
    float trim;
    /// The gate or expander, after trim and before the EQ. gate_open is the linear level its key
    /// must reach to open; 0 turns it off. It closes again below gate_close (gate_open or less: the
    /// hysteresis), once gate_hold samples have passed. Closed, the gain is gate_floor (linear, 0 to
    /// 1: the range). gate_ratio 0 is a gate; above 0 it is an expander, below gate_open the level
    /// falling (gate_ratio + 1) dB for every dB in, down to gate_floor. Opening, the gain rises by
    /// gate_attack (linear per sample, 1 / the attack time); closing, it falls by the factor
    /// gate_release per sample (gate_floor ^ (1 / the release time)).
    float gate_open;
    float gate_close;
    float gate_floor;
    float gate_ratio;
    float gate_attack;
    float gate_release;
    float gate_hold;
    /// Sections on the key only (the sound is not filtered); {1, 0, 0, 0, 0} passes through.
    feral_biquad gate_key[FERAL_GATE_KEY_SECTIONS];
    /// The EQ bands; {1, 0, 0, 0, 0} passes through. Coefficient changes interpolate over one buffer.
    feral_biquad eq[FERAL_INPUT_EQ_BANDS];
    /// The compressor's threshold as a linear level; 0 turns it off.
    float comp_threshold;
    /// 1 or more: 4 brings 4 dB over the threshold down to 1 dB over.
    float comp_ratio;
    /// The level follower's per-sample attack and release factors (0 to 1; nearer 1 is slower).
    float comp_attack;
    float comp_release;
    /// Gain after the compressor, linear (single or multiband).
    float comp_makeup;
    /// Non-zero splits the input into FERAL_COMP_BANDS bands with `crossover` and compresses each
    /// with its own `bands` entry; comp_threshold and comp_ratio are then not used.
    int multiband;
    feral_biquad crossover[FERAL_CROSSOVER_SECTIONS];
    feral_comp_band bands[FERAL_COMP_BANDS];
    /// The next linked input (from 0), or -1 for none. Linked inputs' gates share one key and their
    /// compressors one detector, the loudest member's, so a stereo pair or a multichannel stem is
    /// gated and compressed alike. Link them in a ring: a pair each to the other, a stem each channel
    /// to the next and the last back to the first (up to FERAL_LINK_MAX), all with the same parameters.
    int link;
    /// Non-zero splits the processed input into two buses (an active acoustics mic's Early and Late
    /// buses, as a P1 feeds L-ISA): the Early bus (early_eq, then early_gain) is what the input's
    /// taps and delay line carry; the Late bus (late_eq, then late_gain) is what its room sends
    /// carry. Gains are linear and ramp over one buffer; coefficient changes interpolate over one.
    int buses;
    float early_gain;
    float late_gain;
    feral_biquad early_eq[FERAL_BUS_EQ_BANDS];
    feral_biquad late_eq[FERAL_BUS_EQ_BANDS];
    /// Non-zero splits the processed input at a crossover (dual_split: low-pass twice, high-pass
    /// twice, so the two add back up in phase) and adds the low band times dual_low to the high band
    /// times dual_high: an ambisonic channel's dual-band decoder weights. Gains ramp over one buffer.
    /// The input's room sends carry it from before the split.
    int dual_band;
    float dual_low;
    float dual_high;
    feral_biquad dual_split[FERAL_DUAL_SECTIONS];
} feral_input_params;

/// An input with no processing: flat EQ, no compressor, no link.
feral_input_params feral_input_defaults(void);

/// Starts an empty state for inputs by outputs (each up to FERAL_MAX_CHANNELS). Every output starts
/// with no taps and feral_output_defaults(), and the motion is feral_motion_defaults(48000).
/// Returns null when the sizes are out of range.
feral_state *feral_state_create(int inputs, int outputs);

/// Frees a state that was never published (a published one belongs to the core).
void feral_state_destroy(feral_state *state);

/// Adds a gain tap (an input to an output, from 0). Adding the same pair twice sums the gains.
/// Returns 0, or -1 when a channel is out of range.
int feral_state_add_gain(feral_state *state, int input, int output, float gain);

/// Adds a delay tap: the input, delay samples ago, times gain. Delays are clamped to 0 to the core's
/// maximum. Returns 0, or -1 when a channel is out of range. A second delay tap for the same pair
/// makes feral_core_publish refuse the state.
int feral_state_add_delay(feral_state *state, int input, int output, float gain, float delay);

/// Sets one output's processing. Returns 0, or -1 when the output is out of range.
int feral_state_set_output(feral_state *state, int output, const feral_output_params *params);

void feral_state_set_motion(feral_state *state, const feral_motion_params *motion);

/// Sets one input's processing. Returns 0, or -1 when the input is out of range.
int feral_state_set_input(feral_state *state, int input, const feral_input_params *params);

/// Taps in the state so far.
size_t feral_state_tap_count(const feral_state *state);

/// Publishes a state as the next one the audio thread plays, and takes ownership of it.
/// fade_frames is the time every gain change in it takes: 0 means one buffer (a parameter change),
/// more means a crossfade (a renderer or group change; 50 ms in the design). A gain still fading
/// from an earlier publish keeps at least the rest of that fade. Returns 0, or -1 when the state
/// has two delay taps for the same input and output (it is freed and nothing changes).
int feral_core_publish(feral_core *core, feral_state *state, int fade_frames);

/// Publishes a plain gain matrix as the next state: outputs rows of inputs linear gains each
/// (row-major: gains[out * inputs + in]), every output unprocessed. Returns 0, or -1 when the
/// sizes are out of range.
int feral_core_publish_gains(feral_core *core, const float *gains, int inputs, int outputs);

/// Frees render states the audio thread has moved past. Returns how many were freed.
/// Control or housekeeping thread.
size_t feral_core_collect(feral_core *core);

/// Render states still allocated, the current one included.
size_t feral_core_live_states(const feral_core *core);

/// Tells the core the audio thread has stopped and will not call feral_core_render until it is
/// started again (for example after AudioDeviceStop returns). Delay lines and filters are cleared,
/// the next render fades in from silence over one buffer, and every state but the newest can be freed.
void feral_core_audio_detached(feral_core *core);

/// Renders one buffer. inputs holds num_inputs channel pointers (a null pointer is a silent input),
/// outputs num_outputs channel pointers that are overwritten. Inputs the state does not have are
/// ignored and outputs it does not have are silent. Audio thread only: no allocation, no locks.
void feral_core_render(feral_core *core, const float *const *inputs, int num_inputs,
                       float *const *outputs, int num_outputs, int frames);

/// Generated signals for testing outputs with nothing plugged in.
enum {
    FERAL_TEST_OFF = 0,
    FERAL_TEST_PINK = 1, ///< pink noise
    FERAL_TEST_SINE = 2, ///< a sine at sine_hz
};

/// The longest buffer the test signal is generated for, in frames.
#define FERAL_TEST_MAX_FRAMES 4096

/// Replaces engine input 1 with a generated signal at level_db RMS re full scale (a sine's peak is
/// 3 dB higher), or puts input 1 back with FERAL_TEST_OFF. Level changes ramp over one buffer.
/// Any thread.
void feral_core_set_test_signal(feral_core *core, int kind, float level_db, float sine_hz);

typedef struct feral_core_stats {
    /// Buffers rendered.
    uint64_t buffers;
    /// Buffers whose render took more than 80 % of the buffer's duration.
    uint64_t late_buffers;
    /// Times the audio thread picked up a new render state.
    uint64_t state_swaps;
    /// Sequence number of the render state the audio thread is using (0 before the first).
    uint64_t current_state;
    /// Highest share of a buffer's duration taken by one render since the last reset (1 = 100 %).
    float max_load;
    /// Taps playing now, including ones still fading out.
    uint32_t active_taps;
} feral_core_stats;

/// Reads the level meters: the first `inputs` engine inputs as they arrive (with the test signal in
/// place of input 1) and the first `outputs` outputs after their processing, as the device gets them.
/// *_peak: the highest absolute sample since the last read, linear (reading starts it again from 0).
/// *_rms: the RMS level averaged over about 300 ms, linear. Any of the arrays may be null.
/// Any thread, but one reader at a time (the peaks are reset by whoever reads them).
void feral_core_read_meters(feral_core *core, float *input_peak, float *input_rms, int inputs,
                            float *output_peak, float *output_rms, int outputs);

/// Reads each input compressor's deepest gain reduction since the last read, in dB (0 or more;
/// reading starts it again from 0). Any thread, one reader at a time.
void feral_core_read_reduction(feral_core *core, float *reduction_db, int inputs);

/// Reads each input gate's deepest gain reduction since the last read, in dB (0 or more, up to its
/// range; reading starts it again from 0). Any thread, one reader at a time.
void feral_core_read_gate_reduction(feral_core *core, float *reduction_db, int inputs);

/// Samples the analysis tap keeps (a power of two).
#define FERAL_ANALYSIS_FRAMES 8192

/// Picks the input (from 0) whose samples the analysis tap keeps, before and after its EQ and
/// compressor, for a spectrum display; -1 turns it off. Any thread.
void feral_core_set_analysis_input(feral_core *core, int input);

/// Copies the analysed input's newest `frames` samples (up to FERAL_ANALYSIS_FRAMES) before (pre)
/// and after (post) its processing, oldest first. Returns how many samples the tap has taken since
/// the input was picked; when that is fewer than `frames`, the start of each buffer is zeros. One
/// reader at a time.
uint64_t feral_core_read_analysis(feral_core *core, float *pre, float *post, int frames);

/// Samples the timecode tap keeps (a power of two): over a third of a second at 48 kHz.
#define FERAL_TIMECODE_FRAMES 16384

/// Picks the input (from 0) whose raw samples the timecode tap keeps, for reading LTC; -1 turns it
/// off. Any thread.
void feral_core_set_timecode_input(feral_core *core, int input);

/// Copies the timecode tap's samples after `*position` (the count of samples taken so far that the
/// reader has already read) into `out`, up to `frames`, and moves `*position` on. When the reader
/// fell more than FERAL_TIMECODE_FRAMES behind, it skips to the oldest kept sample. Returns how many
/// it copied. One reader at a time.
int feral_core_read_timecode(feral_core *core, float *out, int frames, uint64_t *position);

/// The same per multiband band: reduction_db holds FERAL_COMP_BANDS values per input, input by
/// input (0 for an input that is not multiband).
void feral_core_read_band_reduction(feral_core *core, float *reduction_db, int inputs);

// ----- Rooms (the spatial reverb) -----------------------------------------------------------------
//
// A render state can hold up to FERAL_MAX_ROOMS rooms. Each room is a late tail: the inputs' sends
// are summed, pre-delayed, diffused and fed to a feedback delay network of FERAL_ROOM_LINES lines
// with a three-band decay, and the lines' outputs are taps on the outputs like any other (they fade
// and crossfade the same way). Each input can also have up to FERAL_MAX_REFLECTIONS early
// reflections: copies of it through a wall filter, each at its own delay and gain (gliding and
// crossfading like a delay tap), each panned to outputs by its own taps. The direct sound is never
// delayed by any of this; the reverb is added to the outputs before their processing.

// Core rooms: a show room runs as up to FERAL_ROOM_ZONES of them (its shaping zones).
#define FERAL_MAX_ROOMS 16
#define FERAL_ROOM_ZONES 4
#define FERAL_ROOM_LINES 16
#define FERAL_MAX_REFLECTIONS 16
/// The longest pre-delay, in seconds.
#define FERAL_ROOM_MAX_PREDELAY 0.5
/// The shortest and longest mean line length a room takes, in seconds.
#define FERAL_ROOM_MIN_LINE 0.004
#define FERAL_ROOM_MAX_LINE 0.1
/// The wall filter's sections on each input's reflections.
#define FERAL_REFLECTION_FILTER 2
/// The longest cluster, in seconds.
#define FERAL_ROOM_MAX_CLUSTER 0.3

typedef struct feral_room_params {
    /// Non-zero runs the room. A room that is off is silent and costs nothing; turning it on starts
    /// it empty.
    int on;
    /// Decay times (RT60) in seconds, below crossover[0], between, and above crossover[1]
    /// (0.1 to 30).
    float decay[3];
    /// The decay bands' crossovers in Hz (SPAT uses 177 and 5657).
    float crossover[2];
    /// Samples from the send to the start of the tail (0 to FERAL_ROOM_MAX_PREDELAY). Changes glide.
    float predelay;
    /// The lines' mean length in samples (FERAL_ROOM_MIN_LINE to FERAL_ROOM_MAX_LINE seconds): a
    /// bigger room has longer lines. Changes glide slowly (a slight, brief pitch change in the tail).
    float line_length;
    /// 0 to 1: how much the input is smeared before the lines (input all-passes).
    float diffusion;
    /// 0 to 1: how much the line lengths wander (slowly), which smooths the tail's colour.
    float modulation;
    /// Non-zero makes the room unitary, for active acoustics (Poletti 1995): the network becomes a
    /// multichannel all-pass, (g I + C D)(I + g C D)^-1, whose power gain is 1 at every frequency, so
    /// a room fed by room mics lengthens the loop's decay without adding colouration or feedback risk.
    /// Inputs sent to a line (feral_state_set_room_send_line) take the all-pass whole, its
    /// instantaneous part included; the summed sends hear only its reverberant part, at the level a
    /// normal room gives them. The decay bands other than the middle one shape the tail as before,
    /// which bends the all-pass property a little where they differ from it.
    int unitary;
    /// Samples over which the tail builds up (0: it starts at once): the summed sends reach the lines
    /// through eight taps spread over this time, rising in level. Pre-delay plus onset is at most
    /// FERAL_ROOM_MAX_PREDELAY. Lines fed straight (room mics) are not affected.
    float onset;
    /// The tail's high-pass and low-pass cutoffs in Hz (12 dB per octave each, on the lines' outputs;
    /// 0 is off). These shape what the room plays, room mics' lines included.
    float hpf;
    float lpf;
    /// Varies the input signs, line lengths and wander, so rooms with the same settings (a room's
    /// shaping zones) are decorrelated. 0 is the original pattern.
    int seed;
    /// The late tail's level (linear, 1 as it was); the cluster's is separate.
    float late;
    /// The cluster (L-ISA's bridge between early reflections and the late tail): per line, taps of
    /// the room's input spread over cluster_span samples after the pre-delay, denser as time goes
    /// on, played out with the line. Linear level, 0 off. Its energy is the input's at 1.
    float cluster;
    /// Samples the cluster's taps spread over (up to FERAL_ROOM_MAX_CLUSTER seconds); a bigger
    /// virtual room has a longer one.
    float cluster_span;
    /// 0 to 1: 0 keeps the cluster's taps distinct, 1 smears each through all-passes.
    float cluster_diffusion;
} feral_room_params;

/// A room with a 2 s decay at the given rate, 20 ms lines, 177 Hz and 5657 Hz crossovers, no
/// pre-delay, diffusion 0.7 and modulation 0.5, switched off.
feral_room_params feral_room_defaults(double sample_rate);

/// Sets a room's parameters (room from 0). Returns 0, or -1 when the room is out of range.
int feral_state_set_room(feral_state *state, int room, const feral_room_params *params);

/// Sends an input to a room at a linear gain (adding to any send already there). Sends change over
/// one buffer. Returns 0, or -1 when out of range.
int feral_state_add_room_send(feral_state *state, int input, int room, float gain);

/// Delays an input's send into a room by this many samples (0 to 1 s; it glides when it changes).
/// Not for sends straight into a line. Returns 0, or -1 when out of range.
int feral_state_set_room_send_delay(feral_state *state, int input, int room, float samples);

/// Sends an input's room send (feral_state_add_room_send) straight into one of the room's lines
/// (from 0 to FERAL_ROOM_LINES - 1) instead of the summed input: no pre-delay, no diffusers. For room
/// mics in a unitary room, one line each. -1 puts it back in the sum. Returns 0, or -1 when out of
/// range.
int feral_state_set_room_send_line(feral_state *state, int input, int room, int line);

/// A tap from one of a room's lines (from 0 to FERAL_ROOM_LINES - 1) to an output. Returns 0, or
/// -1 when out of range.
int feral_state_add_room_output(feral_state *state, int room, int line, int output, float gain);

/// Sets an input's early reflections: `count` (up to FERAL_MAX_REFLECTIONS) delays in samples and
/// linear gains, and the wall filter (FERAL_REFLECTION_FILTER sections; null is flat) every one of
/// them goes through. Count 0 removes them. Returns 0, or -1 when out of range.
int feral_state_set_reflections(feral_state *state, int input, int count, const float *delays, const float *gains,
                                const feral_biquad *filter);

/// Pans one of an input's reflections to an output at a linear gain (the reflection's own gain
/// comes on top). Returns 0, or -1 when out of range.
int feral_state_add_reflection_output(feral_state *state, int input, int reflection, int output, float gain);

// The monitor: a binaural render of the speakers on two outputs, for headphones. The control side
// builds a monitor (every speaker's output, distance gain and delay, and HRIR pair) and hands it to
// the core whole; the audio thread convolves each speaker's feed with its pair, 64 samples behind
// the speakers. What the monitor hears is picked per input: the full mix (nothing soloed), only the
// soloed inputs through their panning (solo), or the inputs on PFL straight to the two outputs in
// stereo, with no binaural render and no latency (PFL wins over solo).

typedef struct feral_monitor feral_monitor;

/// The longest HRIR used, in samples (longer ones are cut).
#define FERAL_MONITOR_MAX_HRIR 512
/// The longest distance delay a monitor speaker can have, in samples.
#define FERAL_MONITOR_MAX_DELAY 8192

/// Starts a monitor on outputs left and right (from 0; -1 for none: a monitor with neither is off)
/// at a linear gain. Control thread.
feral_monitor *feral_monitor_create(int left_output, int right_output, float gain);

/// Adds a speaker: its output, a linear gain and delay in samples (0 to FERAL_MONITOR_MAX_DELAY) for
/// its distance, and its HRIR pair (`length` samples each). Returns -1 if the output or the delay is
/// out of range or the monitor is full (FERAL_MAX_CHANNELS speakers).
int feral_monitor_add_speaker(feral_monitor *monitor, int output, float gain, int delay, const float *left,
                              const float *right, int length);

/// Frees a monitor that was never handed to a core.
void feral_monitor_destroy(feral_monitor *monitor);

/// Hands a monitor to the core (which owns it from now on); the audio thread switches at its next
/// buffer. Never null: turn the monitor off with one that has no outputs. Control thread; older
/// monitors are freed by feral_core_collect.
void feral_core_set_monitor(feral_core *core, feral_monitor *monitor);

/// What the monitor hears from one input (from 0): solo non-zero puts it in the solo; pfl_left and
/// pfl_right non-zero put it on PFL at those linear gains on the two monitor outputs. Any thread.
void feral_core_set_listen(feral_core *core, int input, int solo, float pfl_left, float pfl_right);

/// Clears every solo and PFL. Any thread.
void feral_core_clear_listen(feral_core *core);

// The virtual venue: a test mode that stands in for a real room around room microphones, so active
// acoustics (room mics feeding the reverb, the reverb heard again by the mics) can be heard and
// tested with no room, mics or speakers. Each simulated mic replaces one engine input with what a
// mic there would pick up: every speaker's output (at a gain and delay for its distance) one buffer
// later, as an interface's round trip would (a real one adds more), the performers (engine inputs at
// a gain and delay), and the venue's own diffuse reverb, fed by the speakers and the performers.
// A simulated mic clips at +12 dBFS (4.0), so a loop that feeds back stays finite.
// The control side builds a venue whole and hands it to the core, like the monitor. The speakers'
// and performers' history lives in the core, so a new venue picks up where the last one was.

typedef struct feral_venue feral_venue;

/// The most simulated mics, and the longest path delay in seconds.
#define FERAL_VENUE_MAX_MICS 64
#define FERAL_VENUE_MAX_DELAY 1.0

/// Starts an empty venue (no mics: handing it to the core turns the simulation off). Control thread.
feral_venue *feral_venue_create(void);

/// Adds a simulated mic in place of engine input `input` (from 0). Returns the mic's index, or -1
/// when the input is out of range, already a mic, or the venue is full.
int feral_venue_add_mic(feral_venue *venue, int input);

/// What a mic hears from a speaker (engine output, from 0) or a performer (engine input, from 0): a
/// linear gain and a delay in samples (0 to FERAL_VENUE_MAX_DELAY seconds at the core's rate). Returns
/// 0, or -1 when out of range. A performer that is itself a mic is ignored.
int feral_venue_add_speaker_path(feral_venue *venue, int mic, int output, float gain, float delay);
int feral_venue_add_performer_path(feral_venue *venue, int mic, int input, float gain, float delay);

/// The venue's own reverb: a room (its decay, line length and so on; `on` 0 for none) fed by every
/// speaker at speaker_gain and every performer at performer_gain, heard by each mic at mic_gain from
/// its own line, so each mic's reverb is decorrelated from the others'.
void feral_venue_set_room(feral_venue *venue, const feral_room_params *room, float speaker_gain,
                          float performer_gain, float mic_gain);

/// Frees a venue that was never handed to a core.
void feral_venue_destroy(feral_venue *venue);

/// Hands a venue to the core (which owns it from now on); the audio thread switches at its next
/// buffer. Null turns the simulation off. Control thread; older venues are freed by
/// feral_core_collect.
void feral_core_set_venue(feral_core *core, feral_venue *venue);

/// Mics in the venue the audio thread plays now (0 when the simulation is off). Any thread.
int feral_core_venue_mics(const feral_core *core);

/// Reads the counters. When reset_max_load is non-zero, max_load starts again from 0.
void feral_core_get_stats(feral_core *core, feral_core_stats *stats, int reset_max_load);

// MARK: Measurement (active acoustics calibration)
//
// A measurement plays a signal (a sweep) into one output or in place of one input, and records
// chosen inputs (as they arrive: the card's, or the virtual venue's mics) sample-aligned with it,
// while the rest of the show keeps running, except what the measurement silences. The control
// side makes one, hands it to the core, polls feral_measure_done, reads the recordings, and hands
// it back with feral_core_stop_measure before destroying it.

typedef struct feral_measure feral_measure;

/// A measurement of record_frames samples (at least signal_frames) playing `signal`. Null when a
/// size is out of range or memory runs out.
feral_measure *feral_measure_create(const float *signal, int signal_frames, int record_frames);
void feral_measure_destroy(feral_measure *measure);
/// The signal goes into this output (from 0), after its processing. Returns 0 or -1.
int feral_measure_play_output(feral_measure *measure, int output);
/// The signal replaces this input (from 0) before its processing, so its buses, taps and sends all
/// carry it. Returns 0 or -1.
int feral_measure_play_input(feral_measure *measure, int input);
/// Records this input (from 0); returns its slot (from 0), or -1.
int feral_measure_record(feral_measure *measure, int input);
/// Silences this input (from 0) while measuring (the other room mics, to open the loop).
int feral_measure_mute_input(feral_measure *measure, int input);
/// Scales every input's Early and Late bus gains while measuring (1 and 1 leave them; 0 mutes).
void feral_measure_set_buses(feral_measure *measure, float early, float late);
/// Non-zero silences every output but the signal's own.
void feral_measure_set_quiet(feral_measure *measure, int quiet);
/// Samples recorded so far.
int feral_measure_progress(const feral_measure *measure);
/// Non-zero once every sample is recorded.
int feral_measure_done(const feral_measure *measure);
/// Copies up to `frames` samples of a slot's recording into out; returns how many.
int feral_measure_read(const feral_measure *measure, int slot, float *out, int frames);

/// Starts a measurement on the next buffer (replacing any other). Returns 0, or -1 for none.
int feral_core_start_measure(feral_core *core, feral_measure *measure);
/// Stops it and waits (up to a second) until the audio thread lets go of it. Returns 0 when it is
/// free to destroy, -1 if the audio thread still held it (leave it, rather than free it).
int feral_core_stop_measure(feral_core *core, feral_measure *measure);

/// Writes an exponential sine sweep from f0 to f1 Hz (Farina), faded in and out, peak 1.
void feral_log_sweep(float *out, int frames, double sample_rate, double f0, double f1);
/// In-place complex FFT of n points (a power of two); inverse scales by 1/n. Returns 0 or -1.
int feral_fft(double *re, double *im, int n, int inverse);
/// The impulse response from a recording of a signal: ir = IFFT(R S* / (|S|^2 + eps)), its first
/// ir_frames samples. Returns 0 or -1.
int feral_deconvolve(const float *recorded, int recorded_frames, const float *signal, int signal_frames, float *ir,
                     int ir_frames);

#ifdef __cplusplus
}
#endif

#include "feral_geometry.h"

#endif
