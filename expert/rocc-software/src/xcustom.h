// Host-only instrumentation. Count the instructions that the tiler would issue.
#define ROCC_INSTRUCTION_0_R_R(x, a, b, funct) trace_command(funct,(uint64_t)(a),(uint64_t)(b));
#define ROCC_INSTRUCTION(x, d, a, b, funct) d = 0;
