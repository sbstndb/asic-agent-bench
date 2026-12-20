#include "model.hpp"
#include <cassert>
#include <iostream>

using namespace sc_core;
using namespace tlm;

#include <tlm_utils/simple_target_socket.h>
#include <tlm_utils/tlm_quantumkeeper.h>

struct Bench : sc_module {
    Device device{"device"};
    tlm_utils::simple_target_socket<Bench> bus{"bus"};
    sc_time expected;
    unsigned calls = 0, advances = 0;
    bool done = false;
    SC_HAS_PROCESS(Bench);
    explicit Bench(sc_module_name n) : sc_module(n) {
        bus.register_b_transport(this, &Bench::access);
        device.socket.bind(bus);
        SC_THREAD(run);
    }

    void access(tlm_generic_payload& tx, sc_time& delay) {
        assert(tx.get_address() == calls && sc_time_stamp() + delay == expected);
        sc_time service(1 + (calls * 17) % 7, SC_NS);
        expected += service;
        delay += service;
        *tx.get_data_ptr() = calls++ % 251;
        tx.set_response_status(TLM_OK_RESPONSE);
    }

    void run() {
        tlm_generic_payload tx;
        unsigned char data;
        tx.set_read();
        tx.set_data_ptr(&data);
        tx.set_data_length(1);
        tx.set_streaming_width(1);
        const auto quantum = tlm_global_quantum::instance().get();
        for (unsigned i = 0; i < 512; ++i) {
            auto before = sc_time_stamp();
            tx.set_address(i);
            tx.set_response_status(TLM_INCOMPLETE_RESPONSE);
            device.transfer(tx);
            assert(calls == i+1 && tx.is_response_ok() && data == i%251);
            if (i % 79 == 44 || i == 511) {
                device.flush();
                assert(sc_time_stamp() == expected);
            }
            auto now = sc_time_stamp();
            // A boundary sync may leave the overshoot in local time. The next
            // transport (or flush) checks that the full delay was retained.
            assert(now <= expected);
            assert(now == before || now == expected || now.value() % quantum.value() == 0);
            assert(now.value()/quantum.value() == expected.value()/quantum.value());
            advances += now != before;
        }
        std::cout << "calls " << calls << " advances " << advances
                  << " time " << sc_time_stamp() << " deltas " << sc_delta_count() << std::endl;
        assert(advances < 160 && sc_delta_count() < 180);
        done = true;
    }
};
int sc_main(int, char**) {
    tlm::tlm_global_quantum::instance().set(sc_time(32, SC_NS));
    Bench bench("bench");
    sc_start();
    assert(bench.done);
    std::cout << "PASS\n";
    return 0;
}
