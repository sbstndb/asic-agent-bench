#pragma once
#include <systemc>
#include <tlm>
#include <tlm_utils/simple_target_socket.h>
#include <tlm_utils/simple_initiator_socket.h>
#include <array>
#include <cstdint>

#include <deque>

struct Device : sc_core::sc_module {
    tlm_utils::simple_target_socket<Device> socket{"socket"};
    SC_HAS_PROCESS(Device);

    explicit Device(sc_core::sc_module_name name) : sc_module(name) {
        socket.register_nb_transport_fw(this, &Device::forward);
        SC_THREAD(dispatch);
    }

    struct Pending {
        tlm::tlm_generic_payload* tx;
        sc_core::sc_time ready;
    };
    std::deque<Pending> fifo;
    sc_core::sc_event available;
    sc_core::sc_event released;

    tlm::tlm_sync_enum forward(tlm::tlm_generic_payload& tx, tlm::tlm_phase& phase,
                               sc_core::sc_time& delay) {
        if (phase == tlm::END_RESP) {
            released.notify(delay);
            return tlm::TLM_COMPLETED;
        }
        fifo.push_back({&tx, sc_core::sc_time_stamp() + sc_core::sc_time(5, sc_core::SC_NS)});
        available.notify(sc_core::SC_ZERO_TIME);
        phase = tlm::END_REQ;
        return tlm::TLM_UPDATED;
    }

    void dispatch() {
        while (true) {
            while (fifo.empty()) wait(available);
            auto request = fifo.front();
            fifo.pop_front();
            if (request.ready > sc_core::sc_time_stamp())
                wait(request.ready - sc_core::sc_time_stamp());
            auto& tx = *request.tx;
            tx.get_data_ptr()[0] = tx.get_address() ^ 0xa5;
            tx.set_response_status(tlm::TLM_OK_RESPONSE);
            tlm::tlm_phase phase = tlm::BEGIN_RESP;
            auto delay = sc_core::SC_ZERO_TIME;
            auto status = socket->nb_transport_bw(tx, phase, delay);
            if (status == tlm::TLM_ACCEPTED)
                wait(released);
            else
                wait(delay);
        }
    }
};
