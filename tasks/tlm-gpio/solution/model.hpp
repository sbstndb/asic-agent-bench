#pragma once
#include <systemc>
#include <tlm>
#include <cstdint>
#include <tlm_utils/simple_target_socket.h>
#include <cstring>

struct Device : sc_core::sc_module {
    tlm_utils::simple_target_socket<Device> socket{"socket"};
    bool irq = false;

    explicit Device(sc_core::sc_module_name n) : sc_module(n) {
        socket.register_b_transport(this, &Device::access);
    }

    uint8_t level = 0, pending = 0, enabled = 0, rising = 0;

    void sample(uint8_t next) {
        const auto changed = level ^ next;
        pending |= changed & ~(next ^ rising);
        level = next;
        irq = (enabled & pending) != 0;
    }

    void reset() {
        level = pending = enabled = rising = 0;
        irq = false;
    }

    void reg(unsigned offset, bool write, uint32_t& value) {
        if (write) {
            if (offset == 4) rising = value;
            if (offset == 8) enabled = value;
            if (offset == 12) pending &= ~value;
            irq = (enabled & pending) != 0;
        } else {
            const uint8_t values[] = {level, rising, enabled, pending};
            value = values[offset / 4];
        }
    }

    void access(tlm::tlm_generic_payload& tx, sc_core::sc_time& delay) {
        auto address = tx.get_address();
        if (address % 4 || address > 12) {
            tx.set_response_status(tlm::TLM_ADDRESS_ERROR_RESPONSE);
            return;
        }
        uint32_t value = 0;
        if (tx.is_write()) std::memcpy(&value, tx.get_data_ptr(), 4);
        reg(address, tx.is_write(), value);
        if (tx.is_read()) std::memcpy(tx.get_data_ptr(), &value, 4);
        tx.set_response_status(tlm::TLM_OK_RESPONSE);
    }
};
