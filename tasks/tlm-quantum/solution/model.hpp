#pragma once
#include <systemc>
#include <tlm>
#include <cstdint>
#include <tlm_utils/tlm_quantumkeeper.h>
#include <tlm_utils/simple_initiator_socket.h>

struct Device : sc_core::sc_module {
    tlm_utils::simple_initiator_socket<Device> socket{"socket"};
    tlm_utils::tlm_quantumkeeper clock;

    explicit Device(sc_core::sc_module_name n) : sc_module(n) {}
    void start_of_simulation() override { clock.reset(); }

    void transfer(tlm::tlm_generic_payload& tx) {
        auto delay = clock.get_local_time();
        socket->b_transport(tx, delay);
        clock.set(delay);
        if (clock.need_sync()) clock.sync();
    }
    void flush() {
        if (clock.get_local_time() != sc_core::SC_ZERO_TIME) clock.sync();
    }
};
