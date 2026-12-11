// Copyright (C) 2022 MachineWare GmbH. All Rights Reserved.
// Licensed under Apache-2.0. See the accompanying LICENSE.
// Adapted for ASIC Agent Bench.
#pragma once
#include <systemc>
#include <tlm>
#include <cstdint>

using u8 = uint8_t;
enum serial_bits { SERIAL_5_BITS = 5, SERIAL_6_BITS, SERIAL_7_BITS, SERIAL_8_BITS };
enum serial_stop { SERIAL_STOP_1, SERIAL_STOP_1_5, SERIAL_STOP_2 };
enum serial_parity { SERIAL_PARITY_NONE, SERIAL_PARITY_EVEN, SERIAL_PARITY_ODD,
                     SERIAL_PARITY_MARK, SERIAL_PARITY_SPACE };

struct uart : sc_core::sc_module {
    enum { LCR_STP = 4, LCR_PEN = 8, LCR_EPS = 16, LCR_SPB = 32 };
    unsigned pending = 0;
    unsigned threshold = 1;
    bool irq = false;
    explicit uart(sc_core::sc_module_name n) : sc_module(n) {}
    void update() { irq = pending >= threshold; }
    void write_fcr(u8 value) {
        const unsigned levels[] = {1, 4, 8, 14};
        threshold = levels[value >> 6];
        if (value & 2) pending = 0;
        update();
    }
};

constexpr serial_bits uart8250_data_bits(u8 lcr) {
    return (serial_bits)(SERIAL_5_BITS + (lcr & 3));
}

constexpr serial_stop uart8250_stop_bits(u8 lcr) {
    if (lcr & uart::LCR_STP)
        return (lcr & 3) ? SERIAL_STOP_2 : SERIAL_STOP_1_5;
    return SERIAL_STOP_1;
}

static serial_parity uart8250_parity(u8 lcr) {
    if (!(lcr & uart::LCR_PEN))
        return SERIAL_PARITY_NONE;

    if (!(lcr & uart::LCR_SPB)) {
        if (lcr & uart::LCR_EPS)
            return SERIAL_PARITY_EVEN;
        return SERIAL_PARITY_ODD;
    }

    if (lcr & uart::LCR_EPS)
        return SERIAL_PARITY_SPACE;
    return SERIAL_PARITY_MARK;
}
