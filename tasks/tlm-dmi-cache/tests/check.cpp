#include "model.hpp"
#include <cassert>
#include <iostream>

using namespace sc_core;
using namespace tlm;

#include <tlm_utils/simple_target_socket.h>
#include <array>

struct Ram : sc_module {
    tlm_utils::simple_target_socket<Ram> socket{"socket"};
    unsigned calls = 0, grants = 0;
    std::array<unsigned char, 128> banks[2]{};
    unsigned active = 0;
    explicit Ram(sc_module_name n) : sc_module(n) {
        socket.register_b_transport(this, &Ram::access);
        socket.register_get_direct_mem_ptr(this, &Ram::grant);
    }
    void access(tlm_generic_payload& tx, sc_time& delay) {
        ++calls;
        auto a = tx.get_address();
        tx.set_dmi_allowed(false);
        if (a >= 128) {
            tx.set_response_status(TLM_ADDRESS_ERROR_RESPONSE);
            return;
        }
        if (tx.is_write()) banks[active][a] = *tx.get_data_ptr();
        else *tx.get_data_ptr() = banks[active][a];
        delay += sc_time(tx.is_read() ? 2 : 3, SC_NS);
        tx.set_dmi_allowed(a < 96);
        tx.set_response_status(TLM_OK_RESPONSE);
    }
    bool grant(tlm_generic_payload& tx, tlm_dmi& region) {
        ++grants;
        auto base = tx.get_address() & ~31ULL;
        if (base >= 64) return false;
        region.set_start_address(base);
        region.set_end_address(base + 31);
        region.set_dmi_ptr(&banks[active][base]);
        region.set_read_latency(sc_time(2, SC_NS));
        region.set_write_latency(sc_time(3, SC_NS));
        if (base == 0) region.allow_read_write();
        else region.allow_read();
        return true;
    }
};
int sc_main(int, char**) {
    Device master("master");
    Ram ram("ram");
    master.socket.bind(ram.socket);
    sc_start(SC_ZERO_TIME);
    tlm_generic_payload tx;
    unsigned char data;
    tx.set_data_length(1);
    tx.set_streaming_width(1);
    tx.set_data_ptr(&data);
    sc_time delay(1, SC_NS);
    unsigned total = 0;
    auto transfer = [&](unsigned a, bool write) {
        ++total;
        tx.set_address(a);
        tx.set_command(write ? TLM_WRITE_COMMAND : TLM_READ_COMMAND);
        data = total % 251;
        auto previous = delay;
        auto calls = ram.calls;
        tx.set_dmi_allowed(false);
        tx.set_response_status(TLM_INCOMPLETE_RESPONSE);
        master.transfer(tx, delay);
        if (a >= 128) {
            assert(tx.get_response_status() == TLM_ADDRESS_ERROR_RESPONSE && previous == delay);
            return;
        }
        assert(tx.is_response_ok() && data == ram.banks[ram.active][a]);
        assert(delay == previous + sc_time(write ? 3 : 2, SC_NS));
        if (a >= 64 || (a >= 32 && write)) assert(ram.calls == calls + 1);
    };
    for (unsigned round = 0; round < 4; ++round) {
        for (unsigned i = 0; i < 256; ++i) transfer(i % 32, i % 3 == 0);
        ram.socket->invalidate_direct_mem_ptr(31, 31);
        ram.active ^= 1;
        ram.banks[ram.active][31] = 170 + round;
        transfer(31, false);
        for (unsigned i = 0; i < 128; ++i) transfer(32+i%32, i % 16 == 0);
        ram.socket->invalidate_direct_mem_ptr(0, 127);
        for (unsigned a : {64, 95, 96, 127, 128}) transfer(a, false);
    }
    std::cout << "requests " << total << " bus " << ram.calls << " grants " << ram.grants
              << " local " << delay << std::endl;
    assert(ram.calls <= total/4 && ram.grants <= total/4 && sc_time_stamp() == SC_ZERO_TIME);
    std::cout << "PASS\n";
    return 0;
}
