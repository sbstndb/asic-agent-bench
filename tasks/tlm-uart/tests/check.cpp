#include "model.hpp"
#include <cassert>
#include <iostream>

using namespace sc_core;
using namespace tlm;

int sc_main(int, char**) {
    uart u("uart");
    for (unsigned c = 0; c < 256; ++c) {
        assert(unsigned(uart8250_data_bits(c)) == 5 + c % 4);
        auto stop = (c & 4) == 0 ? SERIAL_STOP_1 : c % 4 ? SERIAL_STOP_2 : SERIAL_STOP_1_5;
        assert(uart8250_stop_bits(c) == stop);
        serial_parity parity[] = {SERIAL_PARITY_ODD, SERIAL_PARITY_EVEN,
                                  SERIAL_PARITY_MARK, SERIAL_PARITY_SPACE};
        assert(uart8250_parity(c) == ((c & 8) ? parity[(c >> 4) & 3] : SERIAL_PARITY_NONE));
    }
    for (unsigned count = 0; count <= 16; ++count) {
        for (unsigned level : {1u, 4u, 8u, 14u}) {
            unsigned code = level == 1 ? 0 : level == 4 ? 1 : level == 8 ? 2 : 3;
            u.pending = count;
            u.irq = count < level;
            u.write_fcr(code << 6);
            assert(u.pending == count && u.irq == (count >= level));
            u.write_fcr((code << 6) | 2);
            assert(!u.irq && !u.pending);
        }
    }
    std::cout << "256 LCR values, 68 threshold cases" << std::endl;
    std::cout << "PASS\n";
    return 0;
}
