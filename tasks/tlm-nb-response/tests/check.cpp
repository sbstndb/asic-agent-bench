#include "model.hpp"
#include <array>
#include <tlm_utils/simple_initiator_socket.h>
#include <cassert>
#include <iostream>

using namespace sc_core;
using namespace tlm;

struct Source : sc_module {
    tlm_utils::simple_initiator_socket<Source> socket{"socket"};
    static constexpr unsigned count = 24;
    std::array<tlm_generic_payload, count> packets;
    unsigned char data[count]{};
    sc_time issued[count];
    sc_time free_at;
    sc_event finish;
    unsigned received = 0;
    bool held = false;
    bool done = false;
    SC_HAS_PROCESS(Source);

    explicit Source(sc_module_name n) : sc_module(n) {
        socket.register_nb_transport_bw(this, &Source::backward);
        SC_THREAD(send);
        SC_THREAD(release);
    }

    void send() {
        for (unsigned i = 0; i < count; ++i) {
            if (i) wait(i % 6 == 0 ? 20 : 1, SC_NS);
            auto& tx = packets[i];
            tx.set_read();
            tx.set_address((37*i + 11) % 256);
            tx.set_data_ptr(&data[i]);
            tx.set_data_length(1);
            tx.set_streaming_width(1);
            issued[i] = sc_time_stamp();
            tlm_phase phase = BEGIN_REQ;
            sc_time delay;
            auto result = socket->nb_transport_fw(tx, phase, delay);
            assert(result == TLM_UPDATED && phase == END_REQ);
            assert(delay == SC_ZERO_TIME && sc_time_stamp() == issued[i]);
        }
        wait(50, SC_NS);
        assert(received == count && !held);
        done = true;
    }

    tlm_sync_enum backward(tlm_generic_payload& tx, tlm_phase& phase, sc_time& delay) {
        assert(!held && phase == BEGIN_RESP && delay == SC_ZERO_TIME);
        const unsigned i = received++;
        assert(i < count && &tx == &packets[i] && tx.is_response_ok());
        assert(data[i] == (((37*i + 11) % 256) ^ 0xa5));
        assert(sc_time_stamp() == std::max(issued[i] + sc_time(5, SC_NS), free_at));
        std::cout << i << " BEGIN_RESP " << sc_time_stamp() << std::endl;
        if (i % 3 == 0) {
            held = true;
            finish.notify(3, SC_NS);
            return TLM_ACCEPTED;
        }
        delay = sc_time(i % 3 == 1 ? 2 : 1, SC_NS);
        free_at = sc_time_stamp() + delay;
        if (i % 3 == 1) {
            phase = END_RESP;
            return TLM_UPDATED;
        }
        return TLM_COMPLETED;
    }

    void release() {
        while (true) {
            wait(finish);
            tlm_phase phase = END_RESP;
            sc_time delay(1, SC_NS);
            auto now = sc_time_stamp();
            free_at = now + delay;
            auto status = socket->nb_transport_fw(packets[received-1], phase, delay);
            assert(status == TLM_COMPLETED && sc_time_stamp() == now);
            held = false;
        }
    }
};

int sc_main(int, char**) {
    Device device("device");
    Source master("master");
    master.socket.bind(device.socket);
    sc_start(250, SC_NS);
    assert(master.done && master.received == Source::count);
    std::cout << "PASS\n";
    return 0;
}
