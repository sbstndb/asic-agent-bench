#pragma once
#include <systemc>
#include <tlm>
#include <cstdint>
#include <deque>

struct Sample {
    bool reset, in_valid, in_ready, out_valid, out_ready;
    uint8_t in_data, out_data;
};

struct Scoreboard {
    std::deque<uint8_t> queue;

    bool observe(const Sample& s) {
        if (s.reset) {
            queue.clear();
            return true;
        }
        const bool pop = !queue.empty() && s.out_ready;
        const bool ready = queue.size() < 3 || pop;
        if (s.in_ready != ready || s.out_valid != !queue.empty()) return false;
        if (!queue.empty() && s.out_data != queue.front()) return false;
        if (pop) queue.pop_front();
        if (s.in_valid && ready) queue.push_back(s.in_data);
        return true;
    }
};
