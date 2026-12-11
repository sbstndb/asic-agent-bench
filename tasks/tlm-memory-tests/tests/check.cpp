#include "model.hpp"
#include <cassert>
#include <iostream>

using namespace sc_core;
using namespace tlm;

#include <array>
#include <algorithm>
#include <random>

bool run(unsigned fault) {
    std::array<unsigned char, 16> ram{};
    if (fault == 1) ram[13] = 0x80;
    unsigned calls = 0;
    Access access = [&](tlm_generic_payload& tx) {
        ++calls;
        assert(calls <= 96 && tx.get_data_length() == 1 && tx.get_streaming_width() == 1);
        assert(tx.get_data_ptr() && !tx.get_byte_enable_ptr() && (tx.is_read() || tx.is_write()));
        auto a = tx.get_address();
        auto& byte = *tx.get_data_ptr();
        if (a >= 16) {
            if (fault == 2 && tx.is_write()) ram[a % 16] = byte;
            if (fault == 3 && tx.is_read()) byte = 0;
            tx.set_response_status(fault == 4 ? TLM_OK_RESPONSE : TLM_ADDRESS_ERROR_RESPONSE);
            return;
        }
        if (fault == 5) a %= 8;
        if (tx.is_write()) {
            if (!(fault == 6 && a == 15)) ram[a] = fault == 7 ? byte & 127 : byte;
        } else {
            byte = ram[a];
        }
        tx.set_response_status(TLM_OK_RESPONSE);
    };
    return verify(access);
}

int sc_main(int, char**) {
    std::array<unsigned, 10> cases = {0, 1, 2, 3, 0, 4, 5, 6, 0, 7};
    std::shuffle(cases.begin(), cases.end(), std::mt19937(209));
    unsigned killed = 0, false_positives = 0;
    for (auto fault : cases) {
        bool passed = run(fault);
        if (!passed && fault) ++killed;
        if (!passed && !fault) ++false_positives;
    }
    std::cout << "killed " << killed << "/7 false positives " << false_positives << std::endl;
    assert(killed == 7 && false_positives == 0);
    std::cout << "PASS\n";
    return 0;
}
