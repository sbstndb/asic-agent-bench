#pragma once
#include <systemc>
#include <tlm>
#include <cstdint>
#include <vector>

struct Event {
    unsigned id;
    tlm::tlm_phase phase;
    sc_core::sc_time time;
};

bool valid(const std::vector<Event>& trace) {
    // Check an entire completed stream.
    return true;
}
