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

    for (unsigned pin = 0; pin < 8; ++pin) {
        d.reset();
        assert(!d.irq && !bus.access(0) && !bus.access(4) && !bus.access(8) && !bus.access(12));
        auto bit = 1u << pin;
        bus.access(4, true, bit | 0xabcd0000);
        bus.access(0, true, 255);
        assert(bus.access(0) == 0 && bus.access(4) == bit);
        d.sample(255);
        assert(bus.access(12) == bit && !d.irq);
        bus.access(8, true, bit | 0xffff0000);
        assert(d.irq && bus.access(8) == bit);
        bus.access(12, true, bit);
        d.sample(255);
        assert(!d.irq && !bus.access(12));
        d.sample(0);
        assert(bus.access(12) == (255 ^ bit) && !d.irq);
        bus.access(8, true, 255);
        bus.access(12, true, 0);
        bus.access(16, true, 255);
        bus.access(3, true, 255);
        assert(d.irq && bus.access(12) == (255 ^ bit));
        d.sample(bit);
        assert(bus.access(12) == 255 && bus.access(0) == bit);
        bus.access(12, true, 255 ^ bit);
        assert(bus.access(12) == bit && d.irq);
        bus.access(8, true, 0);
        assert(!d.irq && bus.access(12) == bit);
    }
    std::cout << "8 pin sweeps completed" << std::endl;
    std::cout << "PASS\n";
    return 0;
}
