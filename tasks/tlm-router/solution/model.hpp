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
        const auto address = tx.get_address();
        const auto length = tx.get_data_length();
        const bool memory = address >= 0x1000 && address < 0x1100;
        const bool peripheral = address >= 0x8000 && address < 0x8020;
        const auto offset = address - (memory ? 0x1000 : 0x8000);
        const unsigned size = memory ? 256 : 32;
        if ((!memory && !peripheral) || length > size - offset) {
            tx.set_response_status(tlm::TLM_ADDRESS_ERROR_RESPONSE);
            return;
        }
        tx.set_address(offset);
        delay += sc_core::sc_time(2, sc_core::SC_NS);
        auto& destination = memory ? ram : io;
        destination->b_transport(tx, delay);
        tx.set_address(address);
    }
};
