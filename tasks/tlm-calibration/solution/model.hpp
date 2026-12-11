#pragma once
#include <systemc>
#include <tlm>
#include <cstdint>
#include <cstring>

struct Model {
    unsigned next[4]{}, row[4]{}, cycle = 0;
    void reset() { *this = Model{}; }
    void read(tlm::tlm_generic_payload& tx, sc_core::sc_time& delay) {
        uint32_t a = tx.get_address();
        uint32_t data = a * 0x01010101u ^ 0x13579bdfu;
        std::memcpy(tx.get_data_ptr(), &data, 4);
        tx.set_response_status(tlm::TLM_OK_RESPONSE);
        unsigned bank = a % 4, start = std::max(cycle, next[bank]);
        bool hit = next[bank] && row[bank] == a / 4;
        next[bank] = start + (hit ? 2 : 6);
        row[bank] = a / 4;
        delay += sc_core::sc_time(start + 1 - cycle, sc_core::SC_NS);
        cycle = start + 1;
    }
};
