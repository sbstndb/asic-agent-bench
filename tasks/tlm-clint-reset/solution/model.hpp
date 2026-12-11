// Copyright (C) 2022 MachineWare GmbH. All Rights Reserved.
// Licensed under Apache-2.0. See the accompanying LICENSE.
// Adapted for ASIC Agent Bench.
#pragma once
#include <systemc>
#include <tlm>
#include <cstdint>
#include <map>

struct peripheral : sc_core::sc_module {
    explicit peripheral(sc_core::sc_module_name n) : sc_module(n) {}
    unsigned resets = 0;
    void reset() { ++resets; }
};

struct clint : peripheral {
    using Line = sc_core::sc_signal<bool, sc_core::SC_MANY_WRITERS>;
    std::map<unsigned, Line*> irq_timer, irq_sw;
    sc_core::sc_event m_trigger;
    sc_core::sc_time m_time_reset;
    unsigned callbacks = 0;
    SC_HAS_PROCESS(clint);
    explicit clint(sc_core::sc_module_name n) : peripheral(n) {
        SC_METHOD(update_timer);
        sensitive << m_trigger;
        dont_initialize();
    }
    void update_timer() {
        ++callbacks;
        for (auto& it : irq_timer) it.second->write(true);
    }
    void reset();
};

inline void clint::reset() {
    peripheral::reset();

    m_time_reset = sc_core::sc_time_stamp();
    m_trigger.cancel();

    for (auto& it : irq_sw)
        it.second->write(false);
    for (auto& it : irq_timer)
        it.second->write(false);
}
