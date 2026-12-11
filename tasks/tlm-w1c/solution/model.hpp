/*
 * This implements a thin Register API. It's somewhat compatible with the
 * Xilinx regapi tools including the RegAPI that made it into QEMU.
 *
 * Copyright (c) 2022 Advanced Micro Devices Inc.
 * Written by Edgar E. Iglesias.
 *
 * Permission is hereby granted, free of charge, to any person obtaining a copy
 * of this software and associated documentation files (the "Software"), to deal
 * in the Software without restriction, including without limitation the rights
 * to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
 * copies of the Software, and to permit persons to whom the Software is
 * furnished to do so, subject to the following conditions:
 *
 * The above copyright notice and this permission notice shall be included in
 * all copies or substantial portions of the Software.
 *
 * THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
 * IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
 * FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL
 * THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
 * LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
 * OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
 * THE SOFTWARE.
 */
// Adapted for ASIC Agent Bench. See origin.json for scope and revisions.
#pragma once
#include <systemc>
#include <tlm>
#include <cstdint>

struct Device : sc_core::sc_module {
    using T = uint32_t;
    struct Fields { T ro, w1c, rsvd, unimp, cor; };
    Fields info[2]{};
    T regs[2]{};
    explicit Device(sc_core::sc_module_name n) : sc_module(n) {}

    T access(bool is_read, unsigned i, T val) {
        const auto regindex = i;
        if (is_read) {
            val = regs[regindex];

            /* Clear bits marked as clear-on-read.  */
            regs[regindex] &= ~info[i].cor;
        } else {
            /* 'val' must be left untouched for correct debug output */
            T no_wr = info[i].ro | info[i].w1c | info[i].rsvd | info[i].unimp;
            if (no_wr) {
                regs[regindex] &= no_wr;
                regs[regindex] |= (val & ~no_wr);
                regs[regindex] &= ~(val & info[i].w1c);
            } else {
                regs[regindex] = val;
            }
        }
        return is_read ? val : regs[regindex];
    }
};
