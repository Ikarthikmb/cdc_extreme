// =============================================================================
// handshake_rx_buggy.v — Naive Handshake Receiver (BUGGY)
//
// Problem:
//   This receiver implements a 4-phase request-acknowledge handshake but
//   samples the incoming `req` signal using a FREE-RUNNING destination clock.
//   If `req` transitions near a rising edge of `clk_dst`, the sampling FF
//   goes metastable — exactly the same failure mode as a 1-FF synchroniser.
//
//   In a 4-phase handshake:
//     Sender: raise req → wait for ack → lower req → wait for ack-deassert
//     Receiver: detect req → raise ack → detect req-deassert → lower ack
//
//   The receiver below "detects req" by sampling it on clk_dst.  Because the
//   sender operates in its own independent clock domain there is no guarantee
//   req changes safely relative to clk_dst.
//
// Reference: Yun & Donohue (1996) identified this as the root cause their
//            pausible-clocking technique eliminates.
// =============================================================================
`timescale 1ns/1ps

module handshake_rx_buggy (
    input  wire clk_dst,     // Free-running destination clock
    input  wire rst_n,
    input  wire req,         // Handshake request — from a DIFFERENT clock domain
    output reg  ack,         // Acknowledgement back to sender
    output reg  data_valid   // Pulse high for one cycle when new data is ready
);

    // BUG: req is sampled directly with no synchronisation margin.
    // A single-FF "synchroniser" is used — inadequate for the same reasons
    // as sync_1ff_buggy.v.
    reg req_r;

    always @(posedge clk_dst or negedge rst_n) begin
        if (!rst_n) begin
            req_r      <= 1'b0;
            ack        <= 1'b0;
            data_valid <= 1'b0;
        end else begin
            req_r <= req;          // UNSAFE CDC sampling — can go metastable!
            ack   <= req_r;        // Acknowledge one cycle after (potentially metastable) sample
            data_valid <= req_r & ~ack;   // Rising-edge detect on the (potentially bad) value
        end
    end

endmodule
