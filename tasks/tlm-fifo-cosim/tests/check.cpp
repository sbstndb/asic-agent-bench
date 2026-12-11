#include "model.hpp"
#include <cassert>
#include <iostream>

using namespace sc_core;
using namespace tlm;

#include "Vfifo.h"
#include <random>

int sc_main(int, char**) {
    sc_signal<bool> clk, reset, valid, ready, ov, accept;
    sc_signal<uint32_t> data, output;
    Vfifo rtl("rtl");
    rtl.clk(clk);
    rtl.reset(reset);
    rtl.in_valid(valid);
    rtl.in_ready(ready);
    rtl.in_data(data);
    rtl.out_data(output);
    rtl.out_ready(accept);
    rtl.out_valid(ov);
    std::mt19937 rng(561);
    Scoreboard monitor;
    unsigned injections = 0;
    for (unsigned cycle = 0; cycle < 768; ++cycle) {
        reset = cycle % 113 == 0;
        valid = rng() % 3 != 0;
        accept = rng() % 2;
        data = rng() & 255;
        clk = false;
        sc_start(1, SC_NS);
        Sample sample{reset.read(), valid.read(), ready.read(), ov.read(), accept.read(),
                      uint8_t(data.read()), uint8_t(output.read())};
        if (!sample.reset) {
            auto check_fault = [&](Sample changed) {
                auto copy = monitor;
                assert(!copy.observe(changed));
                ++injections;
            };
            auto bad = sample;
            bad.in_ready = !bad.in_ready;
            check_fault(bad);
            bad = sample;
            bad.out_valid = !bad.out_valid;
            check_fault(bad);
            if (sample.out_valid) {
                bad = sample;
                bad.out_data ^= 1u << (cycle % 8);
                check_fault(bad);
            }
        }
        assert(monitor.observe(sample));
        clk = true;
        sc_start(1, SC_NS);
    }
    rtl.final();
    std::cout << "768 cycles, " << injections << " faults detected" << std::endl;
    std::cout << "PASS\n";
    return 0;
}
