#include "model.hpp"
#include <cassert>
#include <iostream>

using namespace sc_core;
using namespace tlm;

int sc_main(int, char**) {
    Device d("regs");
    d.info[0] = {0x000000ff, 0x00ff0000, 0x0f000000, 0xf0000000, 0x0000f000};
    d.regs[1] = 0xcafe;
    for (unsigned flags = 0; flags < 256; ++flags) {
        for (unsigned clear = 0; clear < 256; ++clear) {
            d.regs[0] = 0xa500005a | (flags << 16);
            const uint32_t word = 0x5a00fcff | (clear << 16);
            const uint32_t expected = 0xa500fc5a | ((flags & ~clear) << 16);
            assert(d.access(false, 0, word) == expected);
            assert(d.access(true, 0, 0) == expected);
            assert(d.regs[0] == (expected & ~0xf000u));
            assert(d.regs[1] == 0xcafe);
        }
    }
    assert(d.access(false, 1, 0x12345678) == 0x12345678);
    std::cout << "65536 flag/clear combinations tested" << std::endl;
    std::cout << "PASS\n";
    return 0;
}
