.PHONY: run compile
 
VENDOR  ?= CADENCE
GUI     ?= 1
COV     ?= 1  
export GUI
export COV
		
SIMPROBE ?= /home/user/matrix_calc
EXTERN_COMPILE_OPTS?=
DEBUG_SCRIPT?=

ALL_SV_FILES   := $(shell find $(SIMPROBE) -name "*.sv")
PKG_FILES      := $(filter %_pkg.sv, $(ALL_SV_FILES))
OTHER_SV_FILES := $(filter-out %_pkg.sv, $(ALL_SV_FILES))
SV_FILES       := $(PKG_FILES) $(OTHER_SV_FILES)

MY_VAR="SRMA (i)"
MY_VAR2 = $(filter-out ,$(MY_VAR))
$(info MY_VAR2=${MY_VAR})

ifeq (${GUI}, 1)
	options_for_run = -gui
endif

ifeq ($(VENDOR), SYNOPSYS) ############################ SYNOPSYS ############################
	tool_for_compile =  vcs
	options_for_compile = -sverilog -debug_access+all -full64 -kdb
	
	ifeq (${COV}, 1)
		options_for_compile += -cm line+cond+tgl+fsm+branch+assert
		options_for_run     += -cm line+cond+tgl+fsm+branch+assert
	endif

	ifeq (${GUI}, 1)
		options_for_run += -gui=verdi 
	endif

	ifneq ($(DEBUG_SCRIPT), )
		options_for_run += -ucli -ucli2Proc -do $(DEBUG_SCRIPT)
	endif
	tool_for_run = ./simv

else ifeq ($(VENDOR), CADENCE) ############################ CADENCE ############################
	SNAPSHOT = sim_snapshot

	tool_for_compile = xrun -elaborate
	options_for_compile = -64bit -snapshot $(SNAPSHOT)
	options_for_compile += -timescale 1ns/1ps -override_timescale
	options_for_compile += -access +rwc
	options_for_compile += -xmerror CUVUNC 
	
	# --- UPDATE 2: Change Top-Level Module Name ---
	options_for_compile += -top tb_top
	options_for_compile += -nowarn NONPRT

	# Instrument the snapshot for coverage at the elaboration stage
	ifeq (${COV}, 1)
		options_for_compile += -coverage all -covoverwrite
	endif

	tool_for_run = xrun
	options_for_run = -64bit -snapshot $(SNAPSHOT) -R
	
	# Enable coverage tracking at runtime
	ifeq (${COV}, 1)
		options_for_run += -coverage all -covoverwrite
	endif

	ifeq (${GUI}, 1)
		options_for_run += -gui
	endif

	export WSEED := $(shell bash -c 'echo $$RANDOM')
	SEED ?= ${WSEED}
	options_for_run += -seed ${SEED}
endif

build:
	${tool_for_compile} ${options_for_compile} $(EXTERN_COMPILE_OPTS) ${SV_FILES}
	@echo 'build'
 
run:
	${tool_for_run} ${options_for_run} ${SIM_OPTS}
	@echo 'run'

help:
	@echo 'VENDOR        - $(VENDOR)'
	@echo 'GUI           - $(GUI)'
	@echo 'COV           - $(COV)'
	@echo 'compile       - compile test without running'
	@echo 'run           - run simulation of test'
 
all: build run