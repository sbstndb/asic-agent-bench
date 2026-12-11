#pragma once
#include <systemc>
#include <tlm>
#include <cstdint>
#include <functional>

using Access = std::function<void(tlm::tlm_generic_payload&)>;

bool verify(Access& access) {
    tlm::tlm_generic_payload tx;
    tx.set_data_length(1);
    tx.set_streaming_width(1);
    unsigned char data;
    tx.set_data_ptr(&data);
    auto probe = [&](unsigned address, bool write, unsigned char value) {
        tx.set_command(write ? tlm::TLM_WRITE_COMMAND : tlm::TLM_READ_COMMAND);
        tx.set_address(address);
        tx.set_response_status(tlm::TLM_INCOMPLETE_RESPONSE);
        data = write ? value : 0x55;
        access(tx);
        auto status = address < 16 ? tlm::TLM_OK_RESPONSE : tlm::TLM_ADDRESS_ERROR_RESPONSE;
        return tx.get_response_status() == status && data == value;
    };
    for (unsigned i = 0; i < 16; ++i)
        if (!probe(i, false, 0) || !probe(i, true, 0x80 + i)) return false;
    if (!probe(16, true, 0xff) || !probe(20, false, 0x55)) return false;
    for (unsigned i = 0; i < 16; ++i)
        if (!probe(i, false, 0x80 + i)) return false;
    return true;
}
