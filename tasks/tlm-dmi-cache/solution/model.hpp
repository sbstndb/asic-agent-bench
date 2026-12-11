#pragma once
#include <systemc>
#include <tlm>
#include <cstdint>
#include <tlm_utils/simple_initiator_socket.h>

struct Device : sc_core::sc_module {
    tlm_utils::simple_initiator_socket<Device> socket{"socket"};
    tlm::tlm_dmi region;
    bool valid = false;

    explicit Device(sc_core::sc_module_name n) : sc_module(n) {
        socket.register_invalidate_direct_mem_ptr(this, &Device::invalidate);
    }

    void invalidate(sc_dt::uint64 first, sc_dt::uint64 last) {
        if (first <= region.get_end_address() && last >= region.get_start_address())
            valid = false;
    }

    void transfer(tlm::tlm_generic_payload& tx, sc_core::sc_time& delay) {
        const auto address = tx.get_address();
        if (valid && address >= region.get_start_address() && address <= region.get_end_address()
                  && (tx.is_read() ? region.is_read_allowed() : region.is_write_allowed())) {
            auto& byte = region.get_dmi_ptr()[address - region.get_start_address()];
            if (tx.is_read()) {
                *tx.get_data_ptr() = byte;
                delay += region.get_read_latency();
            } else {
                byte = *tx.get_data_ptr();
                delay += region.get_write_latency();
            }
            tx.set_response_status(tlm::TLM_OK_RESPONSE);
            return;
        }
        socket->b_transport(tx, delay);
        if (tx.is_response_ok() && tx.is_dmi_allowed()) {
            tlm::tlm_dmi grant;
            if (socket->get_direct_mem_ptr(tx, grant)) {
                region = grant;
                valid = true;
            }
        }
    }
};
