# CDC Extreme — Clock Domain Crossing Test Suite

A reference implementation of nine landmark CDC techniques, each with:

- **Buggy RTL** — the naive / broken implementation that exposes the problem
- **Corrected RTL** — the fix with inline comments explaining every decision
- **Testbench** — injects metastability (via `force`/`release`) and compares both designs side-by-side
- **Simulation Makefile** — one-command compile + run inside Docker (Icarus Verilog)
- **README** — problem description, paper reference, waveform guide

---

## Design Index

| # | Technique | Paper / Origin | Status |
|---|-----------|---------------|--------|
| 01 | 2-FF Synchronizer | Chaney & Molnar, 1973 | ✅ |
| 02 | Pausible Clocking | Yun & Donohue, 1996 | ✅ |
| 03 | Async FIFO + Gray-coded pointers | Cummings, 2002 | 🔜 |
| 04 | Mesochronous clocking (DLL phase align) | Mesgarzadeh et al., 2004 | 🔜 |
| 05 | GALS + Network-on-Chip | Various, 2004–2008 | 🔜 |
| 06 | Hybrid sync (dual-rail + one-hot) | Lin & Lach, 2010s | 🔜 |
| 07 | Formal CDC verification (SVA) | Cadence/Synopsys, 2010s | 🔜 |
| 08 | Pausible bisynchronous FIFO | Intel Loihi 2, 2023 | 🔜 |
| 09 | PALS gradient clocking | Bund, Függer et al., 2020–2023 | 🔜 |

---

## Quick Start

### Prerequisites
- Docker (any recent version)

### Run a single design

```bash
# Build image + run design 01
./scripts/run_sim.sh 01

# Run design 02
./scripts/run_sim.sh 02
```

### Run all designs

```bash
./scripts/run_all.sh
```

### Interactive Docker shell

```bash
./scripts/init_docker.sh
# Inside container:
make -C 01_two_ff_synchronizer/sim all
```

### Top-level Makefile shortcuts

```bash
make docker-build    # Build image only
make sim-01          # Run CDC #1
make sim-02          # Run CDC #2
make all             # Run everything
make clean           # Remove output files
```

---

## Repo Structure

```
cdc_extreme/
├── Dockerfile
├── docker-compose.yml
├── Makefile
├── scripts/
│   ├── init_docker.sh    # Build image, drop into interactive shell
│   ├── run_sim.sh        # Run one design: ./scripts/run_sim.sh 01
│   └── run_all.sh        # Run all designs in sequence
│
├── 01_two_ff_synchronizer/
│   ├── README.md
│   ├── rtl/
│   │   ├── sync_1ff_buggy.v       # Single-FF — exposes the problem
│   │   └── sync_2ff_corrected.v   # Cascaded 2-FF — Chaney & Molnar fix
│   ├── tb/
│   │   └── tb_sync.v              # Metastability injection, side-by-side compare
│   └── sim/
│       ├── Makefile
│       └── output/                # *.log, *.vcd (generated)
│
└── 02_pausible_clocking/
    ├── README.md
    ├── rtl/
    │   ├── handshake_rx_buggy.v      # Free-running clock — setup violations
    │   ├── pausible_clock_gen.v      # Ring-oscillator behavioral model
    │   └── pausible_rx_corrected.v   # Yun-Donohue pausible receiver
    ├── tb/
    │   └── tb_pausible.v
    └── sim/
        ├── Makefile
        └── output/
```

---

## Viewing Waveforms

Each simulation writes a `.vcd` file to `<design>/sim/output/`. Open it with GTKWave:

```bash
gtkwave 01_two_ff_synchronizer/sim/output/waves_sync.vcd
```

Inside Docker:

```bash
./scripts/init_docker.sh
# then:
gtkwave 01_two_ff_synchronizer/sim/output/waves_sync.vcd &
```

---

## Tool Stack

| Tool | Purpose |
|------|---------|
| Icarus Verilog (`iverilog` / `vvp`) | Compile and simulate |
| GTKWave | Waveform viewer |
| Docker (Ubuntu 22.04 base) | Reproducible environment |
| GNU Make | Build orchestration |
