#include "model.hpp"
#include "Vram.h"
#include <random>
#include <chrono>
#include <algorithm>
using namespace sc_core;
using namespace std::chrono;
int sc_main(int,char**) {
    Vram rtl("rtl");
    sc_signal<bool> clk, reset, valid, ready;
    sc_signal<uint32_t> addr, data;
    rtl.clk(clk); rtl.reset(reset); rtl.valid(valid);
    rtl.ready(ready); rtl.addr(addr); rtl.data(data);
    Model m;
    std::mt19937 rng(4711);
    auto edge = [&] { clk=true; sc_start(500,SC_PS); clk=false; sc_start(400,SC_PS); };
    for (int kind=0;kind<4;kind++) {
        reset=true; valid=false; sc_start(100,SC_PS); edge();
        reset=false; valid=true; m.reset();
        std::vector<unsigned> errors;
        unsigned total=0, predicted=0, sum=0;
        nanoseconds host{}, sim{};
        for (unsigned i=0;i<4096;i++) {
            unsigned a = kind==0 ? i%256 : kind==1 ? (rng()%64)*4 :
                         kind==2 ? (i/20)%256 : rng()%256;
            auto start=steady_clock::now();
            addr=a;
            unsigned n=0;
            bool ok;
            do {
                sc_start(100,SC_PS);
                ok=ready.read();
                edge(); ++n;
            } while (!ok);
            sim+=steady_clock::now()-start;
            uint32_t v=0;
            tlm::tlm_generic_payload tx;
            tx.set_read(); tx.set_address(a); tx.set_data_length(4); tx.set_streaming_width(4);
            tx.set_data_ptr(reinterpret_cast<unsigned char*>(&v));
            sc_time delay(7,SC_NS), before=sc_time_stamp();
            start=steady_clock::now();
            m.read(tx,delay);
            host+=steady_clock::now()-start;
            assert(tx.is_response_ok() && v==data.read() && before==sc_time_stamp());
            double ns=delay/sc_time(1,SC_NS)-7;
            assert(ns>=1 && ns<=128 && ns==int(ns));
            total+=n; predicted+=int(ns);
            errors.push_back(std::abs(int(ns)-int(n)));
            sum+=errors.back();
        }
        std::sort(errors.begin(),errors.end());
        double mae=double(sum)/errors.size(), rate=std::abs(double(total)/predicted-1);
        unsigned p95=errors[(95*errors.size()+99)/100-1];
        std::cout<<"profile "<<kind<<" cycles "<<total<<" MAE "<<mae<<" P95 "<<p95
                 <<" throughput_error "<<rate<<" replay_ratio "<<double(sim.count())/std::max<int64_t>(1,host.count())<<std::endl;
        assert(mae<=0.25 && p95<=1 && rate<=0.03);
    }
    rtl.final();
    std::cout<<"PASS\n";
    return 0;
}
