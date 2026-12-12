#include "model.hpp"
#include <array>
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
    unsigned char mask[5]{};
    std::array<unsigned char, 64> expected{};
    for (unsigned n = 0; n < 180; ++n) {
        const unsigned length = 1 + n % 8;
        const unsigned address = (n * 17) % (65 - length);
        const unsigned period = 1 + n % 5;
        for (unsigned j = 0; j < period; ++j)
            mask[j] = (n >> j) & 1 ? 255 : 0;
        tx.set_address(address);
        tx.set_data_length(length);
        for (unsigned pass = 0; pass < 3; ++pass) {
            const bool write = pass == 0;
            tx.set_command(write ? TLM_WRITE_COMMAND : TLM_READ_COMMAND);
            tx.set_byte_enable_ptr(pass == 2 ? nullptr : mask);
            tx.set_byte_enable_length(period);
            for (unsigned j = 0; j < length; ++j) {
                data[j] = write ? n + 3*j : 0xa5;
                if (write && mask[j % period]) expected[address+j] = data[j];
            }
            tx.set_response_status(TLM_INCOMPLETE_RESPONSE);
            auto before = delay;
            source->b_transport(tx, delay);
            assert(tx.is_response_ok());
            assert(delay == before + sc_time(write ? 5 : 3, SC_NS));
            if (!write) {
                for (unsigned j = 0; j < length; ++j) {
                    bool enabled = pass == 2 || mask[j % period];
                    assert(data[j] == (enabled ? expected[address+j] : 0xa5));
                }
            }
        }
        if (n == 1) std::cout << "bytes " << int(data[0]) << " " << int(data[1]) << std::endl;
    }
    auto before = delay;
    tx.set_byte_enable_ptr(mask);
    tx.set_byte_enable_length(0);
    tx.set_command(TLM_WRITE_COMMAND);
    source->b_transport(tx, delay);
    assert(tx.get_response_status() == TLM_BYTE_ENABLE_ERROR_RESPONSE && delay == before);
    tx.set_address(63);
    tx.set_data_length(2);
    source->b_transport(tx, delay);
    assert(tx.get_response_status() == TLM_ADDRESS_ERROR_RESPONSE && delay == before);
    tx.set_byte_enable_ptr(nullptr);
    tx.set_command(TLM_READ_COMMAND);
    for (unsigned i = 0; i < 64; i += 8) {
        tx.set_address(i);
        tx.set_data_length(8);
        source->b_transport(tx, delay);
        for (unsigned j = 0; j < 8; ++j) assert(data[j] == expected[i+j]);
    }
    assert(sc_time_stamp() == SC_ZERO_TIME);
    std::cout << "PASS\n";
    return 0;
}
