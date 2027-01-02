#pragma once

// A measurement, as the control side builds it and the audio thread plays it (feral_measure_*).

#include "feral_core.h"

#include <atomic>
#include <vector>

struct feral_measure {
    std::vector<float> signal;
    int recordFrames = 0;
    int playOutput = -1;           // from 0, or -1
    int playInput = -1;            // from 0, or -1
    std::vector<int> recordInputs; // slot -> input
    std::vector<std::vector<float>> recordings;
    bool muted[FERAL_MAX_CHANNELS] = {};
    float early = 1, late = 1;
    bool quiet = false;
    // Audio thread: where it is; done once every sample is recorded.
    std::atomic<int> position{0};
    std::atomic<int> done{0};
    // This buffer's slice of the signal, for the input it replaces.
    std::vector<float> chunk = std::vector<float>(FERAL_MAX_FRAMES);
};
