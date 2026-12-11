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
        auto bytes = tx.get_data_ptr();
        auto signed_byte = [](unsigned char x) -> int {
            return x < 128 ? int(x) : int(x) - 256;
        };
        for (unsigned i = 0; i < 4; ++i) {
            int sum = signed_byte(bytes[i]) + signed_byte(bytes[i+4]);
            bytes[i+8] = static_cast<unsigned char>(sum > 127 ? 127 : sum < -128 ? -128 : sum);
        }
        delay += sc_core::sc_time(2, sc_core::SC_NS);
        tx.set_response_status(tlm::TLM_OK_RESPONSE);
    }
};
