export DESIGN_NAME = gcd
export VERILOG_FILES = $(DESIGN_HOME)/src/gcd/gcd.v
export SDC_FILE = /experiment/constraint.sdc
export CORE_UTILIZATION = 25
export CORE_MARGIN = 0.5
export PLACE_DENSITY = 0.35
export TNS_END_PERCENT = 100
export SYNTH_USE_SYN = 0
ifeq ($(PLATFORM),gt2n)
export GT2N_USE_W = w31
export GT2N_USE_VT = svt
export MAX_ROUTING_LAYER = M5
else
export CORNER = TC
export ASAP7_USE_VT = RVT
endif
