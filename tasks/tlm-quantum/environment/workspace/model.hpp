#pragma once
#include <systemc>
#include <tlm>
#include <cstdint>
#include <tlm_utils/simple_initiator_socket.h>

struct Device : sc_core::sc_module {
    tlm_utils::simple_initiator_socket<Device> socket{"socket"};

    explicit Device(sc_core::sc_module_name n) : sc_module(n) {}
    void transfer(tlm::tlm_generic_payload& tx) {
        sc_core::sc_time delay;
        socket->b_transport(tx, delay);
        wait(delay);
    }
    void flush() {}
};
