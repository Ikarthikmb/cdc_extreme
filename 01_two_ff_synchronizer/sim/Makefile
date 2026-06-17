IVERILOG = iverilog
VVP      = vvp

RTL_DIR = ../rtl
TB_DIR  = ../tb
OUT_DIR = output

RTL_SRCS = $(RTL_DIR)/sync_1ff_buggy.v \
           $(RTL_DIR)/sync_2ff_corrected.v

TB_SRC   = $(TB_DIR)/tb_sync.v

SIM_BIN  = $(OUT_DIR)/sim_sync
LOG_FILE = $(OUT_DIR)/sim_sync.log
VCD_FILE = $(OUT_DIR)/waves_sync.vcd

.PHONY: all compile run clean

all: compile run

$(OUT_DIR):
	mkdir -p $@

compile: $(OUT_DIR)
	$(IVERILOG) -g2012 \
	    -I$(RTL_DIR) \
	    -o $(SIM_BIN) \
	    $(RTL_SRCS) $(TB_SRC)
	@echo "[compile] OK -> $(SIM_BIN)"

run: compile
	$(VVP) $(SIM_BIN) | tee $(LOG_FILE)
	@echo ""
	@echo "[run] Log     -> $(LOG_FILE)"
	@echo "[run] Waveform-> $(VCD_FILE)"

clean:
	rm -rf $(OUT_DIR)
