#include "model.hpp"
#include <cassert>
#include <iostream>

using namespace sc_core;
using namespace tlm;

int sc_main(int, char**) {
    clint device("clint");
    clint::Line t0, t7, sw1;
    device.irq_timer = {{0, &t0}, {7, &t7}};
    device.irq_sw = {{1, &sw1}};
    for (unsigned round = 0; round < 4; ++round) {
        sw1.write(true);
        device.m_trigger.notify(1, SC_NS);
        sc_start(2, SC_NS);
        assert(sw1 && t0 && t7 && device.callbacks == round+1);
        device.m_trigger.notify(5, SC_NS);
        const auto now = sc_time_stamp();
        device.reset();
        sc_start(1, SC_NS);
        assert(!sw1 && !t0 && !t7);
        assert(device.m_time_reset == now && device.resets == round+1);
        sc_start(7, SC_NS);
        assert(!t0 && !t7 && device.callbacks == round+1);
        std::cout << "reset " << now << " callbacks " << device.callbacks << std::endl;
    }
    std::cout << "PASS\n";
    return 0;
}
