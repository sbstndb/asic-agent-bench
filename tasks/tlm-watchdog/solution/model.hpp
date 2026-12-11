#pragma once
#include <systemc>
#include <tlm>
#include <cstdint>
#include <tlm_utils/simple_target_socket.h>
#include <cstring>

struct Device : sc_core::sc_module {
    tlm_utils::simple_target_socket<Device> socket{"socket"};
    bool irq = false;
    bool expired = false;
    bool enabled = false;
    uint32_t period = 0;
    sc_core::sc_event timeout;

    SC_HAS_PROCESS(Device);
    explicit Device(sc_core::sc_module_name n) : sc_module(n) {
        socket.register_b_transport(this, &Device::access);
        SC_METHOD(on_timeout);
        sensitive << timeout;
        dont_initialize();
    }

    void on_timeout() {
        if (irq) {
            expired = true;
            enabled = false;
        } else {
            irq = true;
            timeout.notify(sc_core::sc_time(4, sc_core::SC_NS));
        }
    }

    void arm(bool start) {
        timeout.cancel();
        irq = expired = false;
        enabled = start && period != 0;
        if (enabled) timeout.notify(sc_core::sc_time(period, sc_core::SC_NS));
    }

    void reset() {
        arm(false);
        period = 0;
    }

    void reg(unsigned offset, bool write, uint32_t& value) {
        if (!write) {
            const uint32_t values[] = {period, enabled, 0, unsigned(irq) + 2u * expired};
            value = values[offset / 4];
        } else if (offset == 0 && !enabled) {
            period = value;
        } else if (offset == 4) {
            arm(value & 1);
        } else if (offset == 8 && value == 0xcafe && enabled) {
            arm(true);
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
