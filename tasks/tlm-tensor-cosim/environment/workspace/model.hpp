#pragma once
#include <systemc>
#include <tlm>
#include <cstdint>
#include <tlm_utils/simple_target_socket.h>
#include <cstring>

struct Device : sc_core::sc_module {
    tlm_utils::simple_target_socket<Device> socket{"socket"};
    explicit Device(sc_core::sc_module_name n) : sc_module(n) {
        socket.register_b_transport(this, &Device::compute);
    }
    void compute(tlm::tlm_generic_payload& tx, sc_core::sc_time& delay) {
        tx.set_response_status(tlm::TLM_GENERIC_ERROR_RESPONSE);
    }
};
