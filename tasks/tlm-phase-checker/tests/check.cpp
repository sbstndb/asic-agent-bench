#include "model.hpp"
#include <cassert>
#include <iostream>

using namespace sc_core;
using namespace tlm;

#include <algorithm>
#include <random>
using Trace = std::vector<Event>;

Trace burst(unsigned a, unsigned b) {
    return {{a, BEGIN_REQ, sc_time(1, SC_NS)}, {a, END_REQ, sc_time(2, SC_NS)},
            {b, BEGIN_REQ, sc_time(2, SC_NS)}, {b, END_REQ, sc_time(3, SC_NS)},
            {b, BEGIN_RESP, sc_time(5, SC_NS)}, {b, END_RESP, sc_time(6, SC_NS)},
            {a, BEGIN_RESP, sc_time(6, SC_NS)}, {a, END_RESP, sc_time(7, SC_NS)}};
}

int sc_main(int, char**) {
    unsigned errors = 0, mutants = 0, legal = 0, false_positives = 0;
    auto check = [&](const Trace& trace, bool good) {
        const bool answer = valid(trace);
        if (good) {
            ++legal;
            false_positives += !answer;
        } else {
            ++mutants;
            errors += answer;
        }
    };
    check({}, true);
    std::mt19937 rng(44);
    for (unsigned n = 0; n < 32; ++n) {
        unsigned a = n == 0 ? 0 : rng(), b = a ^ 0x80000000u;
        auto t = burst(a, b);
        check(t, true);
        for (unsigned i = 0; i < t.size(); ++i) {
            auto changed = t;
            changed.erase(changed.begin()+i);
            check(changed, false);
            changed = t;
            changed[i].id ^= 1;
            check(changed, false);
        }
        auto same = burst(a, a);
        check(same, false);
        auto equal = t;
        for (auto& e : equal) e.time = SC_ZERO_TIME;
        check(equal, true);
        auto repeated = equal;
        repeated.insert(repeated.end(), equal.begin(), equal.end());
        check(repeated, true);
        auto overlap = equal;
        std::swap(overlap[1], overlap[2]);
        check(overlap, false);
        overlap = equal;
        std::swap(overlap[5], overlap[6]);
        check(overlap, false);
        std::swap(equal[4].id, equal[6].id);
        std::swap(equal[5].id, equal[7].id);
        check(equal, true);
        std::swap(equal[3], equal[4]);
        check(equal, true);
        std::swap(equal[1], equal[4]);
        check(equal, false);
        t[4].time = sc_time(1, SC_NS);
        check(t, false);
    }
    std::cout << "illegal " << mutants << " missed " << errors << " legal " << legal
              << " false positives " << false_positives << std::endl;
    assert(!errors && !false_positives);
    std::cout << "PASS\n";
    return 0;
}
