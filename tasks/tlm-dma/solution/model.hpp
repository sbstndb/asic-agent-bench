#pragma once
#include <systemc>
#include <tlm>
#include <array>
#include <deque>
#include <cstring>

struct Model {
    void copy(tlm::tlm_generic_payload& tx, unsigned width, unsigned height,
              unsigned stride, const std::vector<unsigned>& masks,
              std::array<uint32_t,256>& ram, sc_core::sc_time& delay) {
        std::deque<unsigned> q;
        unsigned next=0, t=0;
        while (next<width*height || !q.empty()) {
            for (auto it=q.begin();it!=q.end();++it) {
                unsigned i=*it;
                unsigned dst=tx.get_address()+i/width*stride+i%width;
                if (masks.at(t) & (1u<<(dst%4))) continue;
                std::memcpy(&ram[dst],tx.get_data_ptr()+4*i,4);
                q.erase(it);
                break;
            }
            if (next<width*height && q.size()<2) q.push_back(next++);
            ++t;
        }
        delay+=sc_core::sc_time(t,sc_core::SC_NS);
        tx.set_response_status(tlm::TLM_OK_RESPONSE);
    }
};
