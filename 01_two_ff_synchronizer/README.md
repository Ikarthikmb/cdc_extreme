# CDC #01 — Two Flip-Flop Synchronizer

**Reference:** T. J. Chaney and C. E. Molnar, "Characterization of Flip-Flop Devices with Respect to Metastable Operating Region," *IEEE Transactions on Computers*, vol. C-22, no. 8, 1973.

---

## The Problem — Metastability

Every digital flip-flop has a **setup time** (tSU) and **hold time** (tH) window around its clock edge. If the input `D` changes inside this window, the FF cannot resolve to a deterministic 0 or 1 — it enters a **metastable** state: an analog limbo between the two logic levels that may persist for a random duration.

When signals cross between two independently-timed clock domains (CDC), a setup/hold violation can occur on any cycle where the source-domain transition happens to land in the destination clock's capture window. It is *not* an infrequent edge case; it happens statistically on every crossing.

### Why a single FF is not enough

```
         src domain             dst domain
data_in ────────────> [FF1 @ clk_dst] ──> data_out ──> downstream logic
```

If `data_in` changes within tSU of `clk_dst`, FF1's output goes metastable. Because the metastable state is driven **directly** onto `data_out`, every piece of downstream logic sees an indeterminate value — the error fans out instantly.

---

## The Fix — Cascade Two FFs

```
data_in ──> [FF1 @ clk_dst] ──> [FF2 @ clk_dst] ──> data_out
                  ^                     ^
            may go meta             samples q1 ONE full period later
```

FF1 may still go metastable, but it now has a **full clock period T** to resolve before FF2 samples it. The probability that metastability persists beyond time T decays exponentially:

```
P(persist > T) ≈ exp(-T / τ)
```

where τ ≈ 100–200 ps for a 28 nm CMOS flip-flop. At 100 MHz (T = 10 ns), P ≈ 10⁻²² per crossing, which translates to an MTBF of billions of years even at hundreds of MHz data rates.

---

## Files

```
01_two_ff_synchronizer/
├── rtl/
│   ├── sync_1ff_buggy.v       — single-FF, metastability propagates to output
│   └── sync_2ff_corrected.v   — cascaded 2-FF, output is always stable
├── tb/
│   └── tb_sync.v              — injects 'x' via force/release, compares both
└── sim/
    ├── Makefile
    └── output/                — sim_sync.log, waves_sync.vcd (generated)
```

---

## Run Instructions

### Using the top-level script (recommended)

```bash
# From repo root
./scripts/run_sim.sh 01
```

### Using the top-level Makefile

```bash
make sim-01
```

### Manually inside Docker

```bash
docker build -t cdc_extreme .
docker run --rm -v "$(pwd)":/workspace -w /workspace cdc_extreme \
    make -C 01_two_ff_synchronizer/sim all
```

### Directly with Icarus (no Docker)

```bash
cd 01_two_ff_synchronizer/sim
make all
```

---

## Expected Output

```
=================================================================
  CDC TEST: 1-FF (Buggy) vs 2-FF (Corrected) Synchronizer
  Source clock : 100 MHz   Dest clock : 77 MHz
=================================================================

[TEST 1] Normal CDC — data stable well before clock edge
  Buggy   data_out = 1  (expect 1)
  Correct data_out = 1  (expect 1)
  TEST 1 PASS

[TEST 2a] Setup violation — 1-FF BUGGY
  [Xns] METASTABILITY INJECTED into 1-FF
  [Xns] Buggy data_out = x  (metastable — DANGEROUS!)
  [Xns] Metastability resolved in 1-FF

[TEST 2b] Setup violation — 2-FF CORRECTED
  [Xns] METASTABILITY INJECTED into 2-FF stage 1 (q1)
  [Xns] q1 = x (metastable)   data_out (q2) = 1  (STABLE — prev cycle value)
  TEST 2b PASS — output is clean
  ...
```

---

## Viewing the Waveform

```bash
gtkwave 01_two_ff_synchronizer/sim/output/waves_sync.vcd
```

Suggested signal groups:

| Group | Signals |
|-------|---------|
| Clocks | `clk_src`, `clk_dst` |
| Input | `data_in` |
| Buggy path | `dut_buggy/q`, `out_buggy` |
| Corrected path | `dut_corrected/q1`, `dut_corrected/q2`, `out_corrected` |

In TEST 2a zoom in to observe `out_buggy` going to `x` while `out_corrected` stays at a clean logic level.

---

## Synthesis Notes

In real tools, annotate both FFs so the timing engine does not retime across the synchroniser boundary:

**Xilinx / Vivado:**
```verilog
(* ASYNC_REG = "TRUE" *) reg q1, q2;
```

**Synopsys DC:**
```tcl
set_false_path -to [get_cells {sync_2ff_corrected/q1_reg}]
```

**Cadence Genus:**
```tcl
set_multicycle_path 2 -setup -to [get_pins {q2_reg/D}]
```
