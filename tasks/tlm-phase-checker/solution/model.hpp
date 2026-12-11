#pragma once
#include <systemc>
#include <tlm>
#include <cstdint>
#include <vector>

struct Event {
    unsigned id;
    tlm::tlm_phase phase;
    sc_core::sc_time time;
};

#include <unordered_set>

bool valid(const std::vector<Event>& trace) {
    std::unordered_set<unsigned> pending;
    const Event* request = nullptr;
    const Event* response = nullptr;
    sc_core::sc_time last;
    for (const Event& e : trace) {
        if (e.time < last) return false;
        last = e.time;
        if (e.phase == tlm::BEGIN_REQ) {
            if (request || !pending.insert(e.id).second) return false;
            request = &e;
        } else if (e.phase == tlm::END_REQ) {
            if (!request || request->id != e.id) return false;
            request = nullptr;
        } else if (e.phase == tlm::BEGIN_RESP) {
            if (response || !pending.count(e.id) || (request && request->id == e.id))
                return false;
            response = &e;
        } else if (e.phase == tlm::END_RESP) {
            if (!response || response->id != e.id) return false;
            pending.erase(e.id);
            response = nullptr;
        } else {
            return false;
        }
    }
    return pending.empty();
}
