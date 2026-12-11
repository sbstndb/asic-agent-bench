#include <algorithm>
#include "model.hpp"
#include <cassert>
#include <iostream>

using namespace sc_core;
using namespace tlm;

#include "Valu.h"
#include <tlm_utils/simple_initiator_socket.h>
#include <random>

struct Master : sc_module {
    tlm_utils::simple_initiator_socket<Master> socket{"socket"};
    explicit Master(sc_module_name n) : sc_module(n) {}
};

int sc_main(int, char**) {
    Device model("model");
    Master master("master");
    master.socket.bind(model.socket);
    sc_signal<bool> clk, reset, valid, ready, ov, accept;
    sc_signal<uint32_t> a, b;
    sc_signal<uint32_t> result;
    Valu rtl("rtl");
    rtl.clk(clk);
    rtl.reset(reset);
    rtl.in_valid(valid);
    rtl.in_ready(ready);
    rtl.out_valid(ov);
    rtl.out_ready(accept);
    rtl.a(a);
    rtl.b(b);
    rtl.result(result);
    auto tick = [&]() {
        clk = false;
        sc_start(1, SC_NS);
        clk = true;
        sc_start(1, SC_NS);
    };
    reset = true;
    tick();
    reset = false;
    std::mt19937 rng(130);
    tlm_generic_payload tx;
    uint32_t words[3];
    tx.set_data_ptr(reinterpret_cast<unsigned char*>(words));
    tx.set_data_length(sizeof(words));
    tx.set_streaming_width(sizeof(words));
    tx.set_write();
    sc_time delay(3, SC_NS);
    unsigned stalls = 0;
    for (unsigned t = 0; t < 65536; ++t) {
        for (auto& word : words) word = rng();
        words[0] = (words[0] & ~255u) | (t & 255);
        words[1] = (words[1] & ~255u) | (t >> 8);
        uint32_t expected = 0;
        for (int j = 0; j < 32; j += 8) {
            int x = int8_t(words[0] >> j), y = int8_t(words[1] >> j);
            expected |= uint32_t(uint8_t(std::clamp(x+y, -128, 127))) << j;
        }
        a = words[0];
        b = words[1];
        valid = true;
        accept = false;
        if (t && t % 101 == 0) {
            reset = true;
            tick();
            reset = false;
            assert(!ov.read());
        }
        assert(ready.read() && !ov.read());
        tick();
        valid = false;
        tx.set_response_status(TLM_INCOMPLETE_RESPONSE);
        auto before = sc_time_stamp();
        master.socket->b_transport(tx, delay);
        assert(tx.is_response_ok() && sc_time_stamp() == before);
        assert(delay == sc_time(3 + 2*(t+1), SC_NS));
        assert(words[0] == a.read() && words[1] == b.read());
        a = rng();
        b = rng();
        valid = false;
        for (unsigned hold = 0; hold <= t%4; ++hold) {
            if (hold) { tick(); ++stalls; }
            assert(ov.read() && !ready.read());
            assert(result.read() == expected && words[2] == expected);
        }
        valid = false;
        accept = true;
        tick();
    }
    rtl.final();
    std::cout << "65536 vectors, " << stalls << " stalls, delay " << delay << std::endl;
    std::cout << "PASS\n";
    return 0;
}
