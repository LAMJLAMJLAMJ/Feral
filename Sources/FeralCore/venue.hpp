#pragma once

// The virtual venue's settings as the control side builds them (see feral_core.h). The audio thread
// only reads a venue once it has been handed over; the history it reads lives in the core.

#include "feral_core.h"

#include <cstdint>
#include <vector>

struct feral_venue {
    struct Path {
        int channel;    // engine output (speaker paths) or input (performer paths), from 0
        float gain;     // linear
        uint32_t delay; // samples
    };
    struct Mic {
        int input; // the engine input the mic replaces, from 0
        std::vector<Path> speakers;
        std::vector<Path> performers;
    };

    uint64_t sequence = 0;
    std::vector<Mic> mics;
    bool isMic[FERAL_MAX_CHANNELS] = {};

    feral_room_params room{};
    float roomSpeakerGain = 0;
    float roomPerformerGain = 0;
    float roomMicGain = 0;

    // The highest output and input (plus one) any path or the room reads, so the core keeps the
    // history of only those.
    int outputsHeard = 0;
    int inputsHeard = 0;
    std::vector<int> speakers;   // every output a speaker path reads, once each (the room hears them)
    std::vector<int> performers; // every input a performer path reads, once each
};
