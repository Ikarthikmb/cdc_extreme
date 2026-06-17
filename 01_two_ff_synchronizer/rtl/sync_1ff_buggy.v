// =============================================================================
// sync_1ff_buggy.v — Single Flip-Flop Synchronizer (BUGGY)
//
// Problem:
//   A single FF samples data_in directly from the source clock domain.
//   When data_in transitions within the setup/hold window of clk_dst, the
//   FF output becomes metastable.  With only one FF, that metastable state
//   is immediately driven onto data_out and into all downstream logic —
//   there is ZERO resolution time.
//
// Reference: Chaney & Molnar, "Characterization of Flip-Flops in
//            Metastability," IEEE TC, 1973.
//
// NOTE: Do NOT use this in production.  It is here purely to demonstrate
//       the failure mode.
// =============================================================================
`timescale 1ns/1ps

module sync_1ff_buggy (
    input  wire clk_dst,   // Destination-domain clock
    input  wire rst_n,     // Active-low synchronous reset (dst domain)
    input  wire data_in,   // Signal originating in a DIFFERENT clock domain
    output wire data_out   // WARNING: may carry metastable (X) state
);

    reg q;

    always @(posedge clk_dst or negedge rst_n) begin
        if (!rst_n)
            q <= 1'b0;
        else
            // BUG: data_in is sampled with no prior synchronisation stage.
            // If data_in changes within SETUP_TIME of clk_dst's rising edge,
            // q goes metastable and data_out immediately reflects that.
            q <= data_in;
    end

    assign data_out = q;   // Direct — no metastability resolution

endmodule
