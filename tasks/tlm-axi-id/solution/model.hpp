/*
 * Copyright (c) 2018 Xilinx Inc.
 * Written by Edgar E. Iglesias,
 *            Francisco Iglesias.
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
 *
 *
 * References:
 *
 * [1] AMBA AXI and ACE Protocol Specification, ARM IHI 0022D, ID102711
 *
 */
// Adapted for ASIC Agent Bench. See origin.json for scope and revisions.
#pragma once
#include <systemc>
#include <tlm>
#include <cstdint>

enum AXIVersion { V_AXI4 };

class ReadTransaction
{
public:
    ReadTransaction(uint64_t AxAddr,
            uint32_t AxLen,
            uint8_t AxSize,
            uint8_t AxBurst,
            uint32_t AxID,
            uint8_t AxCache,
            uint8_t AxLock,
            uint8_t AxQoS,
            uint8_t AxRegion,
            uint32_t AxUser,
            AXIVersion version) :
        m_AxAddr(AxAddr),
        m_AxLen(AxLen),
        m_AxSize(AxSize),
        m_AxBurst(AxBurst),
        m_AxID(AxID),
        m_AxCache(AxCache),
        m_AxLock(AxLock),
        m_AxQoS(AxQoS),
        m_AxRegion(AxRegion),
        m_AxUser(AxUser),
        m_version(version),
        m_numBeats(AxLen + 1)
    {}

    uint32_t GetID() { return m_AxID; }
private:
    uint64_t m_AxAddr;
    uint32_t m_AxLen;
    uint8_t m_AxSize, m_AxBurst;
    uint32_t m_AxID;
    uint8_t m_AxCache, m_AxLock, m_AxQoS, m_AxRegion;
    uint32_t m_AxUser;
    AXIVersion m_version;
    uint32_t m_numBeats;
};

class WriteTransaction
{
public:
    WriteTransaction(uint64_t AxAddr,
            uint32_t AxLen,
            uint8_t AxSize,
            uint8_t AxBurst,
            uint32_t AxID,
            uint8_t AxCache,
            uint8_t AxLock,
            uint8_t AxQoS,
            uint8_t AxRegion,
            uint32_t AxUser,
            AXIVersion version) :
        m_AxAddr(AxAddr),
        m_AxLen(AxLen),
        m_AxSize(AxSize),
        m_AxBurst(AxBurst),
        m_AxID(AxID),
        m_AxCache(AxCache),
        m_AxLock(AxLock),
        m_AxQoS(AxQoS),
        m_AxRegion(AxRegion),
        m_AxUser(AxUser),

        m_numberBytes(1 << AxSize),
        m_beat(1),
        m_numBeats(AxLen + 1),
        m_version(version)
    {}

    uint32_t GetID() { return m_AxID; }
private:
    uint64_t m_AxAddr;
    uint32_t m_AxLen;
    uint8_t m_AxSize, m_AxBurst;
    uint32_t m_AxID;
    uint8_t m_AxCache, m_AxLock, m_AxQoS, m_AxRegion;
    uint32_t m_AxUser;
    uint32_t m_numberBytes, m_beat, m_numBeats;
    AXIVersion m_version;
};
