#include "model.hpp"
#include "scratchpad.hpp"
#include "Vdma.h"
#include <random>
using namespace sc_core;
int sc_main(int,char**) {
    Vdma dut("dma");
    sc_signal<bool> clk,reset,start,fetch,wr,done;
    sc_signal<uint32_t> base,stride,width,height,blocked,src,index,addr,data;
    dut.clk(clk); dut.reset(reset); dut.start(start); dut.fetch(fetch); dut.wr(wr);
    dut.done(done); dut.base(base); dut.width(width); dut.stride(stride);
    dut.height(height); dut.blocked(blocked); dut.src(src); dut.index(index);
    dut.addr(addr); dut.data(data);
    auto tick=[&]{ clk=true; sc_start(500,SC_PS); clk=false; sc_start(400,SC_PS); };
    reset=true; sc_start(100,SC_PS); tick(); reset=false;
    std::mt19937 rng(228);
    unsigned cycles=0,words=0,conflicts=0;
    Model model;
    for (unsigned trial=0;trial<256;trial++) {
        unsigned w=1+rng()%12,h=trial%8?1+rng()%8:1,s=w+rng()%9,b=rng()%64;
        std::vector<uint32_t> input(w*h);
        for (auto& x:input) x=rng();
        std::vector<unsigned> masks(512);
        for(unsigned j=0;j<masks.size();j++)
            masks[j]=trial%4==0 || j%5==4 ? 0 : 1u<<(rng()%4);
        Scratchpad ram;
        for(auto& x:ram.words) x=rng();
        auto expected=ram.words, predicted=ram.words;
        auto payload=input;
        for(unsigned i=0;i<w*h;i++) expected[b+i/w*s+i%w]=input[i];
        base=b; width=w; stride=s; height=h; start=true;
        sc_start(100,SC_PS); tick(); start=false;
        unsigned t=0,n=0,k=0;
        std::array<bool,256> seen{};
        while (!done.read()) {
            assert(t<masks.size());
            blocked=masks[t]; src=n<input.size()?input[n]:0;
            sc_start(100,SC_PS);
            if(wr.read()) {
                unsigned a=addr.read();
                assert(a>=b && (a-b)/s<h && (a-b)%s<w && !seen[a]);
                unsigned i=(a-b)/s*w+(a-b)%s;
                assert(i<n && data.read()==input[i]);
                assert(ram.write(a,data.read(),masks[t]));
                seen[a]=true; ++k;
            } else if(n>k) ++conflicts;
            if(fetch.read()) {assert(index.read()==n && n<input.size()); ++n;}
            assert(n-k<=2);
            tick(); ++t;
        }
        assert(k==w*h && ram.words==expected);
        if(trial%4==0) assert(t==w*h+1);
        tlm::tlm_generic_payload tx;
        tx.set_write(); tx.set_address(b); tx.set_data_length(input.size()*4);
        tx.set_streaming_width(input.size()*4);
        tx.set_data_ptr(reinterpret_cast<unsigned char*>(payload.data()));
        sc_time delay(3,SC_NS),before=sc_time_stamp();
        model.copy(tx,w,h,s,masks,predicted,delay);
        assert(tx.is_response_ok() && predicted==expected && input==payload);
        assert(delay==sc_time(t+3,SC_NS) && before==sc_time_stamp());
        cycles+=t; words+=n;
    }
    dut.final();
    std::cout<<"words "<<words<<" cycles "<<cycles<<" pending_idle "<<conflicts
             <<" bytes_per_cycle "<<4.*words/cycles<<" bank_utilization "<<words/(4.*cycles)<<"\nPASS\n";
    return 0;
}
