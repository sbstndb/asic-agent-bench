#pragma once
#include <systemc>
#include <tlm>
#include <tlm_utils/simple_target_socket.h>
#include <tlm_utils/simple_initiator_socket.h>
#include <array>
#include <cstdint>

struct Device : sc_core::sc_module {
    tlm_utils::simple_target_socket<Device> socket{"socket"};
    std::array<unsigned char, 64> bytes{};

    explicit Device(sc_core::sc_module_name name) : sc_module(name) {
        socket.register_b_transport(this, &Device::transport);
    }

    void transport(tlm::tlm_generic_payload& tx, sc_core::sc_time& delay) {
        const auto address = tx.get_address();
        const auto length = tx.get_data_length();
        if (address >= bytes.size() || length > bytes.size() - address) {
            tx.set_response_status(tlm::TLM_ADDRESS_ERROR_RESPONSE);
            return;
        }
        const auto mask = tx.get_byte_enable_ptr();
        const auto period = tx.get_byte_enable_length();
        if (mask && period == 0) {
            tx.set_response_status(tlm::TLM_BYTE_ENABLE_ERROR_RESPONSE);
            return;
        }
        auto data = tx.get_data_ptr();
        for (unsigned i = 0; i < length; ++i) {
            if (mask && mask[i % period] == TLM_BYTE_DISABLED)
                continue;
            if (tx.is_write())
                bytes[address + i] = data[i];
            else
                data[i] = bytes[address + i];
        }
        delay += sc_core::sc_time(tx.is_read() ? 3 : 5, sc_core::SC_NS);
        tx.set_response_status(tlm::TLM_OK_RESPONSE);
    }
};
