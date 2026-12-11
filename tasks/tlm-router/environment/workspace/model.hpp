#pragma once
#include <systemc>
#include <tlm>
#include <tlm_utils/simple_target_socket.h>
#include <tlm_utils/simple_initiator_socket.h>
#include <array>
#include <cstdint>

struct Device : sc_core::sc_module {
    tlm_utils::simple_target_socket<Device> socket{"socket"};
    tlm_utils::simple_initiator_socket<Device> ram{"ram"};
    tlm_utils::simple_initiator_socket<Device> io{"io"};

    explicit Device(sc_core::sc_module_name name) : sc_module(name) {
        socket.register_b_transport(this, &Device::transport);
    }

    void transport(tlm::tlm_generic_payload& tx, sc_core::sc_time& delay) {
        ram->b_transport(tx, delay);
    }
};
