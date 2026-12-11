#pragma once
#include <array>
#include <cstdint>
struct Scratchpad {
    std::array<uint32_t,256> words{};
    bool write(unsigned address, uint32_t data, unsigned consumer_mask) {
        if (consumer_mask & (1u << (address%4))) return false;
        words.at(address)=data;
        return true;
    }
};
