IVERILOG = iverilog
VVP      = vvp

RTL_DIR = ../rtl
TB_DIR  = ../tb
OUT_DIR = output

RTL_SRCS = $(RTL_DIR)/handshake_rx_buggy.v \
           $(RTL_DIR)/pausible_clock_gen.v \
           $(RTL_DIR)/pausible_rx_corrected.v

TB_SRC   = $(TB_DIR)/tb_pausible.v

SIM_BIN  = $(OUT_DIR)/sim_pausible
LOG_FILE = $(OUT_DIR)/sim_pausible.log
VCD_FILE = $(OUT_DIR)/waves_pausible.vcd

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
	@echo "[run] Log      -> $(LOG_FILE)"
	@echo "[run] Waveform -> $(VCD_FILE)"

clean:
	rm -rf $(OUT_DIR)
