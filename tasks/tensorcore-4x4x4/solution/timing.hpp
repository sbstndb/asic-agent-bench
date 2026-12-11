#pragma once
struct Timing {
    unsigned free_cycle = 0;
    unsigned predict(bool /*fp8*/) {
        // Dispatch, 64 MAC steps and output handshake at the next edge.
        free_cycle += 66;
        return free_cycle;
    }
};
