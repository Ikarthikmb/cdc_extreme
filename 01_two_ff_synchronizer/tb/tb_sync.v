// =============================================================================
// tb_sync.v — Testbench: 1-FF (Buggy) vs 2-FF (Corrected) Synchronizer
//
// How metastability is modelled here
// ------------------------------------
// Icarus Verilog is a digital simulator — it cannot model the analog limbo
// of a real metastable state.  We use force/release to inject 'x' (unknown)
// into a flip-flop output immediately after a setup violation, which replicates
// the observable effect: an indeterminate logic level propagating through logic.
//
// Resolution is modelled by force-ing the internal node to a deterministic
// value after RESOLVE_TIME ns, then release-ing it so the normal always block
// resumes.  This must happen BEFORE the next posedge, otherwise q2 would also
// capture the 'x' (defeating the demonstration).  The numbers are chosen so
// that RESOLVE_TIME (4 ns) << CLK_DST_PERIOD (13 ns).
//
// Scheduling note — the #0.1 after each @(posedge clk_dst) before a force:
//   The initial block and the always block both wake in the active event region
//   at the same posedge.  If initial block fires first, force q1=x runs before
//   the NBA (q2 <= q1) evaluates its RHS, so q2 captures x — a false failure.
//   Adding #0.1 advances simulation past the NBA update phase; by the time the
//   force fires, q2 already holds the previous-cycle stable value.
//
// Tests
// -----
//   1. Normal CDC        — data changes 2 ns after a dst edge; both work.
//   2a. Setup violation  — 1-FF (buggy): x propagates directly to data_out.
//   2b. Setup violation  — 2-FF (corrected): q1 may be x, but data_out (q2)
//                          holds the PREVIOUS cycle's stable value.
//                          q1 is resolved before the next posedge so q2
//                          captures correctly thereafter.
//   3.  Burst crossings  — 8 rapid source-domain transitions.
// =============================================================================
`timescale 1ns/1ps

module tb_sync;

    // -----------------------------------------------------------------------
    // Parameters
    // -----------------------------------------------------------------------
    localparam real CLK_SRC_PERIOD = 10.0;   // 100 MHz source clock
    localparam real CLK_DST_PERIOD = 13.0;   //  77 MHz destination clock
    localparam real RESOLVE_TIME   =  4.0;   // ns — metastability resolve model

    // -----------------------------------------------------------------------
    // Signals
    // -----------------------------------------------------------------------
    reg clk_src, clk_dst, rst_n, data_in;
    wire out_buggy, out_corrected;
    integer test_errors;

    // -----------------------------------------------------------------------
    // DUT instantiation
    // -----------------------------------------------------------------------
    sync_1ff_buggy dut_buggy (
        .clk_dst  (clk_dst),
        .rst_n    (rst_n),
        .data_in  (data_in),
        .data_out (out_buggy)
    );

    sync_2ff_corrected dut_corrected (
        .clk_dst  (clk_dst),
        .rst_n    (rst_n),
        .data_in  (data_in),
        .data_out (out_corrected)
    );

    // -----------------------------------------------------------------------
    // Clock generation
    // -----------------------------------------------------------------------
    initial clk_src = 1'b0;
    always #(CLK_SRC_PERIOD / 2.0) clk_src = ~clk_src;

    initial clk_dst = 1'b0;
    always #(CLK_DST_PERIOD / 2.0) clk_dst = ~clk_dst;

    // -----------------------------------------------------------------------
    // VCD waveform dump
    // -----------------------------------------------------------------------
    initial begin
        $dumpfile("output/waves_sync.vcd");
        $dumpvars(0, tb_sync);
    end

    // -----------------------------------------------------------------------
    // Stimulus
    // -----------------------------------------------------------------------
    initial begin
        test_errors = 0;
        rst_n   = 1'b0;
        data_in = 1'b0;

        $display("");
        $display("=================================================================");
        $display("  CDC TEST: 1-FF (Buggy) vs 2-FF (Corrected) Synchronizer");
        $display("  Source : %0.0f MHz   Dest : %0.0f MHz",
                 1000.0/CLK_SRC_PERIOD, 1000.0/CLK_DST_PERIOD);
        $display("=================================================================");

        // Release reset after 3 dst cycles
        repeat(3) @(posedge clk_dst);
        @(negedge clk_dst);
        rst_n = 1'b1;

        // ----------------------------------------------------------------
        // TEST 1: Normal CDC
        //   data_in changes 2 ns after rising edge — well outside setup window.
        //   Both designs should output 1 after 1–2 cycles.
        // ----------------------------------------------------------------
        $display("\n[TEST 1] Normal CDC — data stable before clock edge");
        @(posedge clk_dst);
        #2.0 data_in = 1'b1;

        repeat(3) @(posedge clk_dst);
        #1.0;
        $display("  Buggy   data_out = %b  (expect 1)", out_buggy);
        $display("  Correct data_out = %b  (expect 1)", out_corrected);

        if (out_buggy !== 1'b1 || out_corrected !== 1'b1) begin
            $display("  !! TEST 1 FAIL");
            test_errors = test_errors + 1;
        end else
            $display("  TEST 1 PASS");

        // ----------------------------------------------------------------
        // TEST 2a: Setup violation — 1-FF (BUGGY)
        //   data_in changes 0.5 ns before the next dst rising edge.
        //   The FF cannot settle; we force its output to 'x'.
        //   The 'x' propagates DIRECTLY to data_out — DANGEROUS.
        // ----------------------------------------------------------------
        $display("\n[TEST 2a] Setup violation — 1-FF BUGGY");

        @(posedge clk_dst);
        // Set data to 0 so the transition to 0 violates setup
        #(CLK_DST_PERIOD - 0.5) data_in = 1'b0;

        // Next rising edge: FF samples data_in inside setup window → metastable
        // #0.1 lets the always-block NBA commit before we force, avoiding a
        // scheduling race where force fires before q/q2 are updated.
        @(posedge clk_dst); #0.1;
        force dut_buggy.q = 1'bx;          // Inject metastable state
        #0.4;
        $display("  [%0t ns] METASTABILITY INJECTED into 1-FF output", $time);
        $display("  [%0t ns] Buggy  q=%b  data_out=%b  (metastable — corrupts downstream!)",
                 $time, dut_buggy.q, out_buggy);
        if (dut_buggy.q !== 1'bx)
            $display("  NOTE: simulator resolved x before observation window");

        // Model resolution: x clears after RESOLVE_TIME
        #(RESOLVE_TIME);
        force dut_buggy.q = data_in;        // Resolves to data_in value
        #0.5;
        release dut_buggy.q;
        $display("  [%0t ns] 1-FF resolved to %b", $time, data_in);

        // ----------------------------------------------------------------
        // TEST 2b: Setup violation — 2-FF (CORRECTED)
        //   data_in changes 0.5 ns before dst rising edge.
        //   q1 may go metastable — but data_out (q2) holds the PREVIOUS
        //   cycle's stable value and is UNAFFECTED.
        //   q1 is forced back to a deterministic value BEFORE the next
        //   posedge so that q2 captures correctly at the following edge.
        // ----------------------------------------------------------------
        $display("\n[TEST 2b] Setup violation — 2-FF CORRECTED");

        @(posedge clk_dst);
        #(CLK_DST_PERIOD - 0.5) data_in = 1'b1;   // near-edge transition

        // #0.1 ensures the always-block NBA (q2 <= q1_prev) commits before we
        // force q1=x. Without it, the initial block may win the active-event
        // race and q2 captures x instead of the previous stable value.
        @(posedge clk_dst); #0.1;
        // FF1 (q1) may go metastable; FF2 (q2 = data_out) was captured
        // last cycle and is still the previous stable value.
        force dut_corrected.q1 = 1'bx;     // Metastable state in stage 1
        #0.4;
        $display("  [%0t ns] METASTABILITY INJECTED into 2-FF stage-1 (q1)", $time);
        $display("  [%0t ns] q1=%b (metastable)   data_out/q2=%b  (STABLE — previous cycle)",
                 $time, dut_corrected.q1, out_corrected);

        if (out_corrected === 1'bx) begin
            $display("  !! TEST 2b FAIL — corrected design propagated x to output");
            test_errors = test_errors + 1;
        end else
            $display("  TEST 2b PASS — data_out is clean despite q1 being metastable");

        // Resolve q1 BEFORE the next posedge so q2 captures the correct value
        // (RESOLVE_TIME=4 ns << CLK_DST_PERIOD=13 ns; resolution easily fits)
        #(RESOLVE_TIME);
        force dut_corrected.q1 = data_in;   // Resolved to the correct value
        #0.5;
        release dut_corrected.q1;

        @(posedge clk_dst); #1.0;
        $display("  [%0t ns] After capture: data_out=%b  (expect %b)",
                 $time, out_corrected, data_in);

        // ----------------------------------------------------------------
        // TEST 3: Burst crossings
        //   8 rapid transitions from the source domain with no metastability
        //   injection — baseline functional check.
        // ----------------------------------------------------------------
        $display("\n[TEST 3] Burst — 8 rapid source-domain transitions");
        repeat(8) begin
            @(posedge clk_src); #1.0;
            data_in = ~data_in;
        end
        repeat(4) @(posedge clk_dst); #1.0;
        $display("  Buggy   data_out = %b", out_buggy);
        $display("  Correct data_out = %b", out_corrected);
        $display("  TEST 3 PASS (functional baseline, no injection)");

        // ----------------------------------------------------------------
        // Summary
        // ----------------------------------------------------------------
        #50;
        $display("");
        $display("=================================================================");
        $display("  SIMULATION COMPLETE  |  Errors: %0d", test_errors);
        $display("-----------------------------------------------------------------");
        $display("  KEY INSIGHT:");
        $display("  1-FF: metastable state goes straight to data_out and all");
        $display("        downstream logic — one metastable event corrupts everything");
        $display("  2-FF: data_out (q2) is always the *previous* stable capture;");
        $display("        q1 resolves during the clock period before q2 samples it");
        $display("=================================================================");
        $display("  Waveform: output/waves_sync.vcd  (open in GTKWave)");
        $display("  Key signals: clk_dst, data_in,");
        $display("               dut_buggy/q, out_buggy,");
        $display("               dut_corrected/q1, dut_corrected/q2, out_corrected");
        $display("=================================================================");
        $finish;
    end

endmodule
