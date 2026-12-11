#include <algorithm>
#include "model.hpp"
#include <cassert>
#include <iostream>

using namespace sc_core;
using namespace tlm;

#include "Vtensor_core.h"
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
    sc_signal<sc_dt::sc_bv<128>> c, result;
    Vtensor_core rtl("rtl");
    rtl.clk(clk);
    rtl.reset(reset);
    rtl.in_valid(valid);
    rtl.in_ready(ready);
    rtl.out_valid(ov);
    rtl.out_ready(accept);
    rtl.a(a);
    rtl.b(b);
    rtl.c(c);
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
    uint32_t words[6];
    tx.set_data_ptr(reinterpret_cast<unsigned char*>(words));
    tx.set_data_length(sizeof(words));
    tx.set_streaming_width(sizeof(words));
    tx.set_write();
    sc_time delay(3, SC_NS);
    unsigned stalls = 0;
    for (unsigned t = 0; t < 512; ++t) {
        for (auto& word : words) word = rng();
        if (t % 2 == 0)
            for (int j = 2; j < 6; ++j) words[j] = (j%2 ? 0x80000000u : 0x7fffffffu);
        if (t == 0) {
            words[0] = words[1] = 0x80808080;
            words[2] = 0x7fffffff;
            words[3] = 0xffffffff;
        }
        uint32_t expected[4];
        auto lane = [](uint32_t w, int n) { return int((w >> (8*n) & 255) ^ 128) - 128; };
        for (int j = 0; j < 4; ++j) {
            int64_t x = words[j+2];
            if (x >= 2147483648LL) x -= 4294967296LL;
            x += lane(words[0], j & 2) * lane(words[1], j % 2)
               + lane(words[0], (j & 2)+1) * lane(words[1], j % 2+2);
            expected[j] = std::clamp<int64_t>(x, -2147483648LL, 2147483647LL);
        }
        a = words[0];
        b = words[1];
        sc_dt::sc_bv<128> accum;
        for (int j = 0; j < 4; ++j) accum.range(32*j+31, 32*j) = words[j+2];
        c = accum;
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
            for (int j = 0; j < 4; ++j)
                assert(result.read().range(32*j+31, 32*j).to_uint() == expected[j]
                       && words[j+2] == expected[j]);
        }
        valid = false;
        accept = true;
        tick();
    }
    rtl.final();
    std::cout << "512 tiles, " << stalls << " stalls, delay " << delay << std::endl;
    std::cout << "PASS\n";
    return 0;
}
