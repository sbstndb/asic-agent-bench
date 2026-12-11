#include "model.hpp"
#include <cassert>
#include <iostream>

using namespace sc_core;
using namespace tlm;

#include <tlm_utils/simple_initiator_socket.h>
#include <cstring>
struct Master : sc_module {
    tlm_utils::simple_initiator_socket<Master> socket{"socket"};
    explicit Master(sc_module_name n) : sc_module(n) {}
    uint32_t access(unsigned address, bool write = false, uint32_t value = 0) {
        tlm_generic_payload tx;
        tx.set_command(write ? TLM_WRITE_COMMAND : TLM_READ_COMMAND);
        tx.set_address(address);
        tx.set_data_length(4);
        tx.set_streaming_width(4);
        tx.set_data_ptr(reinterpret_cast<unsigned char*>(&value));
        sc_time delay;
        const auto now = sc_time_stamp();
        socket->b_transport(tx, delay);
        assert(delay == SC_ZERO_TIME && sc_time_stamp() == now);
        assert(tx.get_response_status() == (address > 12 || address % 4
            ? TLM_ADDRESS_ERROR_RESPONSE : TLM_OK_RESPONSE));
        return value;
    }
};
int sc_main(int, char**) {
    Device d("device");
    Master bus("bus");
    bus.socket.bind(d.socket);
    sc_start(SC_ZERO_TIME);

    auto advance = [](unsigned ns) {
        sc_start(sc_time(ns, SC_NS));
        if (sc_pending_activity_at_current_time()) sc_start(SC_ZERO_TIME);
    };
    bus.access(4, true, 1);
    assert(!bus.access(4));
    for (unsigned period : {3, 11, 23}) {
        bus.access(0, true, period);
        bus.access(4, true, 1);
        bus.access(0, true, 1);
        assert(bus.access(0) == period && bus.access(4) == 1);
        advance(period - 1);
        assert(!d.irq && !bus.access(12));
        bus.access(8, true, 0xcafe);
        advance(period - 1);
        assert(!d.irq);
        bus.access(8, true, 0xdead);
        advance(1);
        assert(d.irq && bus.access(12) == 1);
        std::cout << "IRQ " << sc_time_stamp() << std::endl;
        advance(3);
        bus.access(8, true, 0xcafe);
        advance(1);
        assert(!d.irq && !d.expired && bus.access(8) == 0);
        advance(period - 1);
        bus.access(12, true, 0);
        assert(d.irq && !d.expired);
        advance(4);
        assert(d.expired && d.irq && bus.access(12) == 3 && !bus.access(4));
        bus.access(4, true, 1);
        advance(1);
        bus.access(4, true, 0);
        advance(period + 5);
        assert(bus.access(12) == 0);
        bus.access(4, true, 1);
        advance(period);
        d.reset();
        advance(6);
        assert(!d.irq && !d.expired && !bus.access(0) && !bus.access(4));
    }
    std::cout << "PASS\n";
    return 0;
}
