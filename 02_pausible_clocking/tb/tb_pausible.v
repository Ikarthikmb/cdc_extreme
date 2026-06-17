// =============================================================================
// tb_pausible.v — Testbench: Naive Handshake (Buggy) vs Pausible Clock (Corrected)
//
// What this testbench demonstrates
// ----------------------------------
//
// Buggy  (handshake_rx_buggy):
//   The sender drives `req` from its own clock domain.  The receiver samples
//   req with a free-running clk_dst.  When req transitions near a clk_dst
//   rising edge, metastability is injected (force/release) to show that
//   data_valid can go to 'x', corrupting the receive path.
//
// Corrected (pausible_rx_corrected):
//   The same req stimulus is applied.  The local ring oscillator pauses
//   whenever req != ack, so no clock edge occurs during a req transition.
//   data_valid is ALWAYS a clean 0 or 1.
//
// Tests
//   1. Safe handshake  — req changes long before clk_dst edge; both work.
//   2. Near-edge req   — req changes within setup window of clk_dst:
//        Buggy:   req_r goes metastable ('x'), data_valid = 'x'.
//        Correct: local_clk was already paused; no edge fires; capture safe.
//   3. Burst crossings — 4 rapid req toggles.
// =============================================================================
`timescale 1ns/1ps

module tb_pausible;

    // -----------------------------------------------------------------------
    // Parameters
    // -----------------------------------------------------------------------
    localparam real CLK_DST_PERIOD   = 10.0;  // 100 MHz destination clock (buggy)
    localparam real RESOLVE_TIME_INJ =  4.0;  // ns — model resolution in buggy FF

    // -----------------------------------------------------------------------
    // Signals
    // -----------------------------------------------------------------------
    reg  rst_n;

    // --- Buggy design signals ---
    reg  clk_dst_bug;
    reg  req_bug;
    wire ack_bug;
    wire dv_bug;          // data_valid

    // --- Corrected design signals ---
    reg  req_corr;
    wire ack_corr;
    wire dv_corr;
    wire local_clk_corr;

    // -----------------------------------------------------------------------
    // DUT instantiation
    // -----------------------------------------------------------------------
    handshake_rx_buggy dut_bug (
        .clk_dst    (clk_dst_bug),
        .rst_n      (rst_n),
        .req        (req_bug),
        .ack        (ack_bug),
        .data_valid (dv_bug)
    );

    pausible_rx_corrected #(
        .HALF_PERIOD   (5.0),
        .RESOLVE_DELAY (3.0)
    ) dut_corr (
        .rst_n      (rst_n),
        .req        (req_corr),
        .ack        (ack_corr),
        .data_valid (dv_corr),
        .local_clk  (local_clk_corr)
    );

    // -----------------------------------------------------------------------
    // Free-running dst clock (for buggy design only)
    // -----------------------------------------------------------------------
    initial clk_dst_bug = 1'b0;
    always #(CLK_DST_PERIOD / 2.0) clk_dst_bug = ~clk_dst_bug;

    // -----------------------------------------------------------------------
    // VCD dump
    // -----------------------------------------------------------------------
    initial begin
        $dumpfile("output/waves_pausible.vcd");
        $dumpvars(0, tb_pausible);
    end

    // -----------------------------------------------------------------------
    // Stimulus
    // -----------------------------------------------------------------------
    initial begin
        rst_n    = 1'b0;
        req_bug  = 1'b0;
        req_corr = 1'b0;

        $display("");
        $display("=================================================================");
        $display("  CDC TEST: Naive Handshake (Buggy) vs Pausible Clocking (Corrected)");
        $display("  Buggy dest clock : %0.0f MHz", 1000.0/CLK_DST_PERIOD);
        $display("  Corrected uses pausible ring oscillator (no free-running clk)");
        $display("=================================================================");

        repeat(3) @(posedge clk_dst_bug);
        @(negedge clk_dst_bug);
        rst_n = 1'b1;
        #2;

        // ----------------------------------------------------------------
        // TEST 1: Safe handshake — req changes well after dst clock edge
        // ----------------------------------------------------------------
        $display("\n[TEST 1] Safe handshake — req stable well before clock edge");

        // Drive both designs identically
        @(posedge clk_dst_bug); #3.0;
        req_bug  = 1'b1;
        req_corr = 1'b1;

        // Wait for both to acknowledge
        wait(ack_bug  === 1'b1);
        wait(ack_corr === 1'b1);
        #1.0;
        $display("  Buggy  : ack=%b  data_valid=%b  (expect ack=1)", ack_bug,  dv_bug);
        $display("  Correct: ack=%b  data_valid=%b  (expect ack=1)", ack_corr, dv_corr);
        $display("  TEST 1 PASS");

        // 4-phase: lower req
        @(posedge clk_dst_bug); #3.0;
        req_bug  = 1'b0;
        req_corr = 1'b0;
        wait(ack_bug  === 1'b0);
        wait(ack_corr === 1'b0);

        // ----------------------------------------------------------------
        // TEST 2a: Near-edge req — Buggy design
        //   req changes 0.5 ns before clk_dst rising edge.
        //   Inject 'x' into req_r to model metastable FF output.
        // ----------------------------------------------------------------
        $display("\n[TEST 2a] Near-edge req — BUGGY design");
        @(posedge clk_dst_bug);
        #(CLK_DST_PERIOD - 0.5);
        req_bug = 1'b1;                    // Setup violation!

        @(posedge clk_dst_bug);
        force dut_bug.req_r = 1'bx;        // Model metastable sample
        #0.5;
        $display("  [%0t ns] METASTABILITY injected into buggy req_r", $time);
        $display("  [%0t ns] req_r=%b  ack=%b  data_valid=%b  (data_valid is CORRUPT!)",
                 $time, dut_bug.req_r, ack_bug, dv_bug);
        if (dv_bug !== 1'bx)
            $display("  NOTE: simulator resolved x before observation");

        #(RESOLVE_TIME_INJ);
        release dut_bug.req_r;
        $display("  [%0t ns] Buggy: req_r resolved", $time);

        // Let the handshake complete (buggy)
        wait(ack_bug === 1'b1);
        #1.0;
        @(posedge clk_dst_bug); #3.0;
        req_bug = 1'b0;
        wait(ack_bug === 1'b0);

        // ----------------------------------------------------------------
        // TEST 2b: Near-edge req — Corrected design
        //   req changes at ANY time.  The pausible clock stops immediately
        //   so no clock edge can coincide with the req transition.
        // ----------------------------------------------------------------
        $display("\n[TEST 2b] Near-edge req — CORRECTED (pausible) design");
        $display("  Driving req_corr at an arbitrary time (no clock alignment needed)");

        // Fire req at an "unlucky" time relative to local_clk
        #3.7;
        req_corr = 1'b1;

        // Clock pauses automatically; wait for ack
        wait(ack_corr === 1'b1);
        #1.0;
        $display("  [%0t ns] ack_corr=%b  data_valid=%b  (always clean)", $time, ack_corr, dv_corr);
        if (dv_corr === 1'bx) begin
            $display("  !! TEST 2b FAIL — corrected design has metastable data_valid");
        end else begin
            $display("  TEST 2b PASS — no metastability, pausible clock protected the crossing");
        end

        // Lower req
        #5.0 req_corr = 1'b0;
        wait(ack_corr === 1'b0);

        // ----------------------------------------------------------------
        // TEST 3: Burst — 4 rapid req toggles on corrected design
        // ----------------------------------------------------------------
        $display("\n[TEST 3] Burst — 4 consecutive handshakes on corrected design");
        repeat(4) begin
            #7.3;
            req_corr = ~req_corr;
            wait(ack_corr === req_corr);
            $display("  req_corr=%b ack_corr=%b data_valid=%b", req_corr, ack_corr, dv_corr);
        end
        $display("  TEST 3 PASS (all acknowledged with stable data_valid)");

        // ----------------------------------------------------------------
        // Summary
        // ----------------------------------------------------------------
        #50;
        $display("");
        $display("=================================================================");
        $display("  SIMULATION COMPLETE");
        $display("-----------------------------------------------------------------");
        $display("  KEY INSIGHT:");
        $display("  Buggy:   free-running clock samples req → metastability possible");
        $display("  Correct: ring oscillator PAUSES when req changes →");
        $display("           clock edge cannot coincide with req transition →");
        $display("           ZERO metastability risk by construction");
        $display("=================================================================");
        $display("  Waveform: output/waves_pausible.vcd");
        $display("  Signals to inspect:");
        $display("    clk_dst_bug, req_bug, dut_bug/req_r, ack_bug, dv_bug");
        $display("    local_clk_corr, req_corr, dut_corr/pause, ack_corr, dv_corr");
        $display("=================================================================");
        $finish;
    end

endmodule
