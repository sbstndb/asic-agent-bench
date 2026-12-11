#pragma once
#include <systemc>
#include <tlm>
#include <cstdint>

struct Sample {
    bool reset, in_valid, in_ready, out_valid, out_ready;
    uint8_t in_data, out_data;
};

struct Scoreboard {
    bool observe(const Sample& s) { return true; }
};
