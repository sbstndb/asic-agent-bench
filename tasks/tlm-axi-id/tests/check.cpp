#include "model.hpp"
#include <cassert>
#include <iostream>

using namespace sc_core;
using namespace tlm;

int sc_main(int, char**) {
    for (uint32_t id : {0u, 255u, 256u, 0x1201u, 0x3401u, 0x80000001u, 0xffffffffu}) {
        ReadTransaction read(0x20, 2, 1, 1, id, 0, 0, 0, 0, 0, V_AXI4);
        WriteTransaction write(0x40, 4, 2, 1, id, 0, 0, 0, 0, 0, V_AXI4);
        std::cout << std::hex << id << " " << read.GetID() << " " << write.GetID() << std::endl;
        assert(read.GetID() == id && write.GetID() == id);
    }
    std::cout << "PASS\n";
    return 0;
}
