#include "model.hpp"
#include <tlm_utils/simple_initiator_socket.h>
#include <cassert>
#include <iostream>

using namespace sc_core;
using namespace tlm;

int sc_main(int, char**) {
    Device device("device");
    struct Master : sc_module {
        tlm_utils::simple_initiator_socket<Master> socket{"socket"};
        explicit Master(sc_module_name n) : sc_module(n) {}
    } master("master");
    auto& source = master.socket;
    source.bind(device.socket);
    sc_start(SC_ZERO_TIME);
    tlm_generic_payload tx;
    unsigned char data[8]{};
    tx.set_data_ptr(data);
    tx.set_streaming_width(8);
    sc_time delay;
    tx.set_data_length(1);
    delay = sc_time(7, SC_NS);
    for (unsigned i = 0; i < 80; ++i) {
        const bool write = i % 2 == 0;
        tx.set_command(write ? TLM_WRITE_COMMAND : TLM_READ_COMMAND);
        tx.set_address((i / 2) % 64);
        data[0] = write ? i + 1 : 0;
        tx.set_response_status(TLM_INCOMPLETE_RESPONSE);
        const auto before = delay;
        source->b_transport(tx, delay);
        std::cout << i << " " << before << " -> " << delay << std::endl;
        assert(tx.is_response_ok());
        assert(data[0] == (write ? i + 1 : i));
        assert(delay == before + sc_time(write ? 5 : 3, SC_NS));
        if (i % 7 == 4) delay = sc_time(1250, SC_PS);
    }
    for (unsigned length = 2; length <= 8; ++length) {
        tx.set_data_length(length);
        tx.set_address(64 - length);
        tx.set_write();
        for (unsigned j = 0; j < length; ++j) data[j] = 3*j + length;
        auto initial = delay;
        source->b_transport(tx, delay);
        assert(tx.is_response_ok() && delay == initial + sc_time(5, SC_NS));
        tx.set_address(65 - length);
        for (auto& byte : data) byte = 0xff;
        source->b_transport(tx, delay);
        assert(tx.get_response_status() == TLM_ADDRESS_ERROR_RESPONSE);
        assert(delay == initial + sc_time(5, SC_NS));
        tx.set_address(64 - length);
        tx.set_read();
        source->b_transport(tx, delay);
        assert(tx.is_response_ok() && delay == initial + sc_time(8, SC_NS));
        for (unsigned j = 0; j < length; ++j) assert(data[j] == 3*j + length);
    }
    tx.set_address(64);
    auto before = delay;
    source->b_transport(tx, delay);
    assert(tx.get_response_status() == TLM_ADDRESS_ERROR_RESPONSE && delay == before);
    assert(sc_time_stamp() == SC_ZERO_TIME);
    std::cout << "PASS\n";
    return 0;
}
