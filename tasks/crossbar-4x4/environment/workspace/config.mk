# Local development copy. The official grader provides immutable constraints.
export PLATFORM = asap7
export DESIGN_NAME = crossbar
export DESIGN_NICKNAME = fabric
export VERILOG_FILES = $(BENCH_RTL)
export SDC_FILE = $(BENCH_SDC)
export DIE_AREA = 0 0 45 45
export CORE_AREA = 1 1 44 44
export PLACE_DENSITY_LB_ADDON = 0.15
export TNS_END_PERCENT = 100
