#include "model.hpp"
#include <cassert>
#include <iostream>

using namespace sc_core;
using namespace tlm;

struct Probe : sc_module {
    tlm_utils::simple_target_socket<Probe> socket{"socket"};
    unsigned visits = 0;
    unsigned latency;
    tlm_command command = TLM_IGNORE_COMMAND;
    unsigned length = 0;
    tlm_generic_payload* original = nullptr;
    sc_dt::uint64 local = 0;
    sc_time arrival;
    explicit Probe(sc_module_name name, unsigned ns) : sc_module(name), latency(ns) {
        socket.register_b_transport(this, &Probe::access);
    }
    void access(tlm_generic_payload& tx, sc_time& delay) {
        ++visits;
        original = &tx;
        command = tx.get_command();
        length = tx.get_data_length();
        local = tx.get_address();
        arrival = delay;
        delay += sc_time(latency, SC_NS);
        if (tx.is_read()) tx.get_data_ptr()[0] = latency;
        tx.set_response_status(local == 7 ? TLM_GENERIC_ERROR_RESPONSE : TLM_OK_RESPONSE);
    }
};

int sc_main(int, char**) {
    Device device("device");
    struct Master : sc_module {
        tlm_utils::simple_initiator_socket<Master> socket{"socket"};
        explicit Master(sc_module_name n) : sc_module(n) {}
    } master("master");
    auto& source = master.socket;
    source.bind(device.socket);
    Probe ram("ram", 3), io("io", 9);
    device.ram.bind(ram.socket);
    device.io.bind(io.socket);
    sc_start(SC_ZERO_TIME);
    tlm_generic_payload tx;
    unsigned char data[8]{};
    tx.set_data_ptr(data);
    tx.set_streaming_width(8);
    sc_time delay;
    for (auto base : {0x1000ULL, 0x8000ULL, 0x100001000ULL}) {
        for (int delta = -1; delta <= 256; ++delta) {
            const auto address = base + delta;
            for (unsigned length : {1u, 3u, 8u}) {
                tx.set_address(address);
                tx.set_data_length(length);
                tx.set_response_status(TLM_INCOMPLETE_RESPONSE);
                tx.set_command(length == 3 ? TLM_WRITE_COMMAND : TLM_READ_COMMAND);
                auto before = delay;
                auto visits = ram.visits + io.visits;
                source->b_transport(tx, delay);
                assert(tx.get_address() == address);
                bool memory = address >= 0x1000 && address + length <= 0x1100;
                bool peripheral = address >= 0x8000 && address + length <= 0x8020;
                if (!memory && !peripheral) {
                    assert(visits == ram.visits + io.visits);
                    assert(tx.get_response_status() == TLM_ADDRESS_ERROR_RESPONSE);
                    assert(delay == before);
                    continue;
                }
                auto& sink = memory ? ram : io;
                assert(visits + 1 == ram.visits + io.visits);
                assert(sink.command == (length == 3 ? TLM_WRITE_COMMAND : TLM_READ_COMMAND));
                assert(sink.length == length);
                assert(sink.original == &tx && sink.local == unsigned(delta));
                assert(sink.arrival == before + sc_time(2, SC_NS));
                assert(delay == sink.arrival + sc_time(sink.latency, SC_NS));
                assert(tx.get_response_status() == (delta == 7 ? TLM_GENERIC_ERROR_RESPONSE : TLM_OK_RESPONSE));
                if (tx.is_read()) assert(data[0] == sink.latency);
            }
        }
    }
    std::cout << "RAM " << ram.visits << " IO " << io.visits << std::endl;
    assert(sc_time_stamp() == SC_ZERO_TIME);
    std::cout << "PASS\n";
    return 0;
}
