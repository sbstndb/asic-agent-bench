#pragma once
#include <systemc>
#include <tlm>
#include <cstdint>
#include <cstring>

struct Model {
    void reset() {}
    void read(tlm::tlm_generic_payload& tx, sc_core::sc_time& delay) {
        uint32_t a = tx.get_address();
        uint32_t data = a * 0x01010101u ^ 0x13579bdfu;
        std::memcpy(tx.get_data_ptr(), &data, 4);
        tx.set_response_status(tlm::TLM_OK_RESPONSE);
        delay += sc_core::sc_time(1, sc_core::SC_NS);
    }
};
