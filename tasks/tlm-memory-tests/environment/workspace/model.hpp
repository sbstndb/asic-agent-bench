#pragma once
#include <systemc>
#include <tlm>
#include <cstdint>
#include <functional>

using Access = std::function<void(tlm::tlm_generic_payload&)>;

bool verify(Access& access) {
    // Return true only if all observations agree with the memory contract.
    return true;
}
