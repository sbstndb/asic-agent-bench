# Local development copy. The controller provides the official wrapper and constraints.
export PLATFORM = asap7
export DESIGN_NAME = sram_system
export VERILOG_FILES = $(BENCH_RTL) $(BENCH_WRAPPER) $(PLATFORM_DIR)/verilog/fakeram7_256x32.sv
export SDC_FILE = $(BENCH_SDC)
export ADDITIONAL_LEFS = $(PLATFORM_DIR)/lef/fakeram7_256x32.lef
export ADDITIONAL_LIBS = $(PLATFORM_DIR)/lib/NLDM/fakeram7_256x32.lib
export DIE_AREA = 0 0 162 164
export CORE_AREA = 2 2 160 162
export MACRO_PLACEMENT_TCL = $(BENCH_MACROS)
export MACRO_PLACE_HALO = 2 2
export PLACE_DENSITY = 0.35
export TNS_END_PERCENT = 100
