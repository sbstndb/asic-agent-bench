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
        for (unsigned i = 0; i < 2; ++i) {
            for (unsigned j = 0; j < 2; ++j) {
                unsigned char* word = bytes + 8 + 4*(2*i + j);
                int32_t initial;
                std::memcpy(&initial, word, sizeof(initial));
                int64_t sum = initial;
                for (unsigned k = 0; k < 2; ++k)
                    sum += signed_byte(bytes[2*i+k]) * signed_byte(bytes[4+2*k+j]);
                int32_t clipped = sum > INT32_MAX ? INT32_MAX :
                                  sum < INT32_MIN ? INT32_MIN : int32_t(sum);
                std::memcpy(word, &clipped, sizeof(clipped));
            }
        }
        delay += sc_core::sc_time(2, sc_core::SC_NS);
        tx.set_response_status(tlm::TLM_OK_RESPONSE);
    }
};
