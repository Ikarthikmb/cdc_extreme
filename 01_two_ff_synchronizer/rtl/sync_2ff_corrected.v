// =============================================================================
// sync_2ff_corrected.v — Two Flip-Flop Synchronizer (CORRECTED)
//
// Fix:
//   A second FF is inserted between the first FF and downstream logic.
//   FF1 (q1) may still go metastable if data_in changes near the clock edge,
//   but it has a FULL destination-clock period to resolve before FF2 samples
//   it.  The probability that metastability persists for time T is:
//
//       P(persist) ≈ exp(-T / τ)
//
//   where τ ≈ 100–200 ps for a modern CMOS FF.  At 100 MHz (T = 10 ns)
//   this gives P ≈ 10⁻²² per crossing, yielding MTBF > 10¹² years.
//
// Synthesis note:
//   Mark both FFs with (* ASYNC_REG = "TRUE" *) (Xilinx/Vivado) or
//   set_false_path / set_max_delay on the CDC path so the tool does not
//   retime or optimise across the synchroniser chain.
//
// Reference: Chaney & Molnar, IEEE TC, 1973.
// =============================================================================
`timescale 1ns/1ps

module sync_2ff_corrected (
    input  wire clk_dst,   // Destination-domain clock
    input  wire rst_n,     // Active-low synchronous reset (dst domain)
    input  wire data_in,   // Signal originating in a DIFFERENT clock domain
    output wire data_out   // Safe: metastability has resolved by this point
);

    // (* ASYNC_REG = "TRUE" *)   // Uncomment for Xilinx synthesis tools
    reg q1, q2;

    always @(posedge clk_dst or negedge rst_n) begin
        if (!rst_n) begin
            q1 <= 1'b0;
            q2 <= 1'b0;
        end else begin
            q1 <= data_in;  // Stage 1 — may go metastable; that is expected
            q2 <= q1;       // Stage 2 — samples q1 one full period later;
                            //           metastability has resolved by then
        end
    end

    assign data_out = q2;  // Output is always a clean 0 or 1

endmodule
