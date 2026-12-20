#include <stdint.h>
#include <assert.h>
static int commands, blocks;
static uint64_t padded_macs, useful_macs;
static void trace_command(int funct, uint64_t pad, uint64_t shape);
#include "include/gemmini.h"

static void trace_command(int funct, uint64_t pad, uint64_t shape) {
    commands++;
    if (funct != k_LOOP_WS_CONFIG_BOUNDS) return;
    blocks++;
    uint64_t padded = 1, useful = 1;
    for (int d = 0; d < 3; d++) {
        unsigned extent = ((shape >> (16*d)) & 65535) * DIM;
        unsigned excess = (pad >> (16*d)) & 65535;
        assert(extent > excess);
        padded *= extent;
        useful *= extent - excess;
    }
    padded_macs += padded;
    useful_macs += useful;
}

int main(void) {
    static elem_t a[128*256], b[256*256], c[128*256];
    for (int i=0;i<128*256;i++) a[i]=((i*37+i/11)%9)-4;
    for (int i=0;i<256*256;i++) b[i]=((i*41+i/17)%7)-3;
    const int shapes[][3]={{1,256,256},{2,256,256},{4,256,256},{8,256,256},
        {16,256,256},{64,256,256},{128,128,128},{64,256,32},{127,93,65}};
    for(unsigned i=0;i<sizeof shapes/sizeof *shapes;i++) {
        int m=shapes[i][0], n=shapes[i][1], k=shapes[i][2];
        matmul_cpu(false,false,m,n,k,a,b,NULL,c,k,n,n,n,1,1,1,
                   NO_ACTIVATION,ACC_SCALE_IDENTITY,0,false);
        for (int row=0;row<m;row++) for (int col=0;col<n;col++) {
            int sum=0;
            for (int j=0;j<k;j++) sum+=a[row*k+j]*b[j*n+col];
            int clipped=sum>127 ? 127 : sum< -128 ? -128 : sum;
            assert(c[row*n+col]==clipped);
        }
        commands=blocks=0;
        padded_macs=useful_macs=0;
        tiled_matmul_auto(m,n,k,a,b,NULL,c,k,n,n,n,
            MVIN_SCALE_IDENTITY,MVIN_SCALE_IDENTITY,MVIN_SCALE_IDENTITY,
            NO_ACTIVATION,ACC_SCALE_IDENTITY,0,false,false,false,false,false,0,WS);
        assert(useful_macs==(uint64_t)m*n*k);
        printf("Gemmini %dx%dx%d commands=%d blocks=%d useful/padded=%.4f\n",
               m,n,k,commands,blocks,(double)useful_macs/padded_macs);
    }
}
