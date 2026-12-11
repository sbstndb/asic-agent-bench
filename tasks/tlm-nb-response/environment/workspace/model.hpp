#pragma once
#include <systemc>
#include <tlm>
#include <tlm_utils/simple_target_socket.h>
#include <tlm_utils/simple_initiator_socket.h>
#include <array>
#include <cstdint>

#include <deque>

struct Device : sc_core::sc_module {
    tlm_utils::simple_target_socket<Device> socket{"socket"};
    SC_HAS_PROCESS(Device);

    explicit Device(sc_core::sc_module_name name) : sc_module(name) {
        socket.register_nb_transport_fw(this, &Device::forward);
    }

    tlm::tlm_sync_enum forward(tlm::tlm_generic_payload& tx, tlm::tlm_phase& phase,
                               sc_core::sc_time& delay) {
        tx.set_response_status(tlm::TLM_GENERIC_ERROR_RESPONSE);
        return tlm::TLM_COMPLETED;
    }
};
