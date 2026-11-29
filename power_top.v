`timescale 1ns/1ps
// ============================================================
//  Power-measurement wrapper. Inputs come from an on-chip LFSR,
//  inputs/outputs are registered, and there is ONE output pin,
//  so pad (I/O) power no longer hides the adder power.
//  Set W, K and DESIGN (W <= 64):
//   0=AxPPA-BK 1=AxPPA-KS 2=AxPPA-LF 3=AxPPA-SK
//   4=Copy 5=ETAI 6=LOA 7=Trunc
//   8=Exact baseline (A+B, tool-selected adder)
//   9..12 = Exact baselines with the same prefix topology
//           (BK, KS, LF, SK) = AxPPA core with K=0
// ============================================================
module power_top #(
    parameter W      = 16,
    parameter K      = 8,
    parameter DESIGN = 8,
    parameter UPPER  = 0     // upper adder of Copy/ETAI/LOA/Trunc:
                             // 0 = '+', 1=BK 2=KS 3=LF 4=SK
)(
    input  wire clk,
    input  wire rst,
    output wire out
);
    reg [127:0] lfsr;
    reg [W-1:0] A, B;
    reg [W:0]   Yq;
    wire [W:0]  Y;

    always @(posedge clk) begin
        if (rst) lfsr <= 128'h0123456789ABCDEF_FEDCBA9876543210;
        else     lfsr <= {lfsr[126:0],
                          lfsr[127] ^ lfsr[125] ^ lfsr[100] ^ lfsr[98]};
        A  <= lfsr[W-1:0];
        B  <= lfsr[2*W-1:W];
        Yq <= Y;
    end

    generate
        if      (DESIGN == 0) axppa_bk     #(W,K) u(A, B, Y);
        else if (DESIGN == 1) axppa_ks     #(W,K) u(A, B, Y);
        else if (DESIGN == 2) axppa_lf     #(W,K) u(A, B, Y);
        else if (DESIGN == 3) axppa_sk     #(W,K) u(A, B, Y);
        else if (DESIGN == 4) copy_approx #(.W(W), .K(K), .UP(UPPER)) u(A, B, Y);
        else if (DESIGN == 5) etai_approx #(.W(W), .K(K), .UP(UPPER)) u(A, B, Y);
        else if (DESIGN == 6) loa_approx   #(.W(W), .K(K), .UP(UPPER)) u(A, B, Y);
        else if (DESIGN == 7) trunc_approx #(.W(W), .K(K), .UP(UPPER)) u(A, B, Y);
        else if (DESIGN >= 9 && DESIGN <= 12)
                              axppa_core #(.W(W), .K(0), .TOPO(DESIGN-9)) u(A, B, Y);
        else                  exact_add    #(W)   u(A, B, Y);
    endgenerate

    assign out = ^Yq;   // one pin keeps all logic alive
endmodule