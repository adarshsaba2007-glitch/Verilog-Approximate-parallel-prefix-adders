`timescale 1ns/1ps
// ============================================================
//  Approximate adders: AxPPA-BK/KS/LF/SK, Copy, ETAI, LOA, Trunc
//  Works for any W >= 1 and any 0 <= K <= W (set only W and K).
//  Y is W+1 bits wide (bit W = carry out).
// ============================================================

// ------------------------------------------------------------
//  Exact baseline adder (A + B). The synthesis tool picks the
//  implementation (on FPGAs, usually the dedicated carry chain).
// ------------------------------------------------------------
module exact_add #(parameter W = 16)(
    input  wire [W-1:0] A, B,
    output wire [W:0]   Y
);
    assign Y = {1'b0, A} + {1'b0, B};
endmodule


// ------------------------------------------------------------
//  Generic exact N-bit parallel prefix adder with carry-in.
//  TOPO: 0 = Brent-Kung, 1 = Kogge-Stone,
//        2 = Ladner-Fischer, 3 = Sklansky
//  Works for any N >= 1 (not only powers of two).
//  s[N-1:0] = sum, s[N] = carry out.
// ------------------------------------------------------------
module pp_add #(
    parameter N    = 4,
    parameter TOPO = 1
)(
    input  wire [N-1:0] a,
    input  wire [N-1:0] b,
    input  wire         cin,
    output wire [N:0]   s
);
    integer i, j, l, d, m, jm, top, M;

    reg [N-1:0] G, P, p0;
    reg [N:0]   sum;

    always @(*) begin
        p0 = a ^ b;
        G  = a & b;
        P  = p0;
        // fold the carry-in into bit 0
        G[0] = G[0] | (P[0] & cin);

        case (TOPO)
        // ---------------- Brent-Kung ----------------
        0: begin
            for (d = 1; d < N; d = d * 2)
                for (i = 2*d - 1; i < N; i = i + 2*d) begin
                    j = i - d;
                    G[i] = G[i] | (P[i] & G[j]);
                    P[i] = P[i] & P[j];
                end
            top = 1;
            for (l = 0; l < 32; l = l + 1)
                if (top * 2 < N) top = top * 2;
            for (d = top; d >= 1; d = d / 2)
                for (i = 3*d - 1; i < N; i = i + 2*d) begin
                    j = i - d;
                    G[i] = G[i] | (P[i] & G[j]);
                    P[i] = P[i] & P[j];
                end
        end
        // ---------------- Ladner-Fischer ----------------
        2: begin
            // level 1: odd positions combine with the even position below
            for (i = 1; i < N; i = i + 2) begin
                j = i - 1;
                G[i] = G[i] | (P[i] & G[j]);
                P[i] = P[i] & P[j];
            end
            // Sklansky network on the odd positions
            M = N / 2;
            for (l = 0; (1 << l) < M; l = l + 1)
                for (m = 0; m < M; m = m + 1)
                    if ((m >> l) & 1) begin
                        jm = ((m >> l) << l) - 1;
                        i  = 2*m + 1;
                        j  = 2*jm + 1;
                        G[i] = G[i] | (P[i] & G[j]);
                        P[i] = P[i] & P[j];
                    end
            // last level: even positions
            for (i = 2; i < N; i = i + 2) begin
                j = i - 1;
                G[i] = G[i] | (P[i] & G[j]);
                P[i] = P[i] & P[j];
            end
        end
        // ---------------- Sklansky ----------------
        3: begin
            for (l = 0; (1 << l) < N; l = l + 1)
                for (i = 0; i < N; i = i + 1)
                    if ((i >> l) & 1) begin
                        j = ((i >> l) << l) - 1;
                        G[i] = G[i] | (P[i] & G[j]);
                        P[i] = P[i] & P[j];
                    end
        end
        // ---------------- Kogge-Stone (default) ----------------
        default: begin
            for (d = 1; d < N; d = d * 2)
                for (i = N - 1; i >= d; i = i - 1) begin
                    j = i - d;
                    G[i] = G[i] | (P[i] & G[j]);
                    P[i] = P[i] & P[j];
                end
        end
        endcase

        // sum bits: s_i = p_i xor carry_into_i
        sum[0] = p0[0] ^ cin;
        for (i = 1; i < N; i = i + 1)
            sum[i] = p0[i] ^ G[i-1];
        sum[N] = G[N-1];
    end

    assign s = sum;
endmodule


// ------------------------------------------------------------
//  AxPPA core: approximate lower K bits, exact prefix adder
//  (topology TOPO) on the upper W-K bits.
// ------------------------------------------------------------
module axppa_core #(
    parameter W    = 8,
    parameter K    = 4,
    parameter TOPO = 1
)(
    input  wire [W-1:0] A,
    input  wire [W-1:0] B,
    output wire [W:0]   Y
);
    localparam [W:0] MASK = {(W+1){1'b1}} >> (W + 1 - K); // K ones
    localparam [W:0] TOP  = MASK ^ (MASK >> 1);           // bit K-1

    localparam N = W - K;                                 // exact width

    wire [W:0] A1 = {1'b0, A};
    wire [W:0] B1 = {1'b0, B};
    wire [W:0] p  = A1 ^ B1;
    wire [W:0] g  = A1 & B1;

    // approximate lower part: s0 = p0, si = pi ^ g(i-1)
    wire [W:0] lo = (p ^ (g << 1)) & MASK;
    // approximate carry into the exact part: g(K-1)
    wire carry_approx = |(g & TOP);

    wire [W:0] hi;
    generate
        if (N > 0) begin : g_exact
            wire [W:0]   Ahi = A1 >> K;
            wire [W:0]   Bhi = B1 >> K;
            wire [N:0]   sh;
            pp_add #(.N(N), .TOPO(TOPO)) u_pp (
                .a(Ahi[N-1:0]), .b(Bhi[N-1:0]),
                .cin(carry_approx), .s(sh));
            assign hi = sh;                    // zero-extended to W+1 bits
        end else begin : g_none
            assign hi = carry_approx;          // K = W: only the carry remains
        end
    endgenerate

    assign Y = (hi << K) | lo;
endmodule


// ------------------------------------------------------------
//  AxPPA wrappers (same ports as before)
// ------------------------------------------------------------
module axppa_bk #(parameter W=16, parameter K=8)(
    input wire [W-1:0] A, B, output wire [W:0] Y);
    axppa_core #(.W(W), .K(K), .TOPO(0)) core(A, B, Y);
endmodule

module axppa_ks #(parameter W=16, parameter K=8)(
    input wire [W-1:0] A, B, output wire [W:0] Y);
    axppa_core #(.W(W), .K(K), .TOPO(1)) core(A, B, Y);
endmodule

module axppa_lf #(parameter W=16, parameter K=8)(
    input wire [W-1:0] A, B, output wire [W:0] Y);
    axppa_core #(.W(W), .K(K), .TOPO(2)) core(A, B, Y);
endmodule

module axppa_sk #(parameter W=16, parameter K=8)(
    input wire [W-1:0] A, B, output wire [W:0] Y);
    axppa_core #(.W(W), .K(K), .TOPO(3)) core(A, B, Y);
endmodule


// ------------------------------------------------------------
//  Exact upper adder with carry-in, shared by the reference
//  adders. UP = 0 : plain '+' (tool-selected adder)
//       UP = 1..4 : explicit prefix adder BK, KS, LF, SK
//  Use the SAME upper adder in all designs you compare.
// ------------------------------------------------------------
module ex_upper #(parameter N = 4, parameter UP = 0)(
    input  wire [N-1:0] a, b,
    input  wire         cin,
    output wire [N:0]   s
);
    generate
        if (UP == 0) begin : g_plus
            assign s = {1'b0, a} + {1'b0, b} + cin;
        end else begin : g_pp
            pp_add #(.N(N), .TOPO(UP-1)) u (.a(a), .b(b), .cin(cin), .s(s));
        end
    endgenerate
endmodule


// ------------------------------------------------------------
//  Copy adder: lower K bits copied from A, no carry-in
// ------------------------------------------------------------
module copy_approx #(parameter W=8, parameter K=4, parameter UP=0)(
    input wire [W-1:0] A, B, output wire [W:0] Y);
    localparam [W:0] MASK = {(W+1){1'b1}} >> (W + 1 - K);
    localparam N = W - K;
    wire [W:0] A1 = {1'b0, A};
    wire [W:0] lo = A1 & MASK;
    wire [W:0] hi;
    generate
        if (N > 0) begin : g_ex
            wire [N:0] sh;
            ex_upper #(.N(N), .UP(UP)) u (.a(A[W-1:K]), .b(B[W-1:K]),
                                          .cin(1'b0), .s(sh));
            assign hi = sh;
        end else begin : g_none
            assign hi = 1'b0;
        end
    endgenerate
    assign Y = (hi << K) | lo;
endmodule


// ------------------------------------------------------------
//  Truncation adder (Trunc-0): lower K bits = 0, no carry-in
// ------------------------------------------------------------
module trunc_approx #(parameter W=8, parameter K=4, parameter UP=0)(
    input wire [W-1:0] A, B, output wire [W:0] Y);
    localparam N = W - K;
    wire [W:0] hi;
    generate
        if (N > 0) begin : g_ex
            wire [N:0] sh;
            ex_upper #(.N(N), .UP(UP)) u (.a(A[W-1:K]), .b(B[W-1:K]),
                                          .cin(1'b0), .s(sh));
            assign hi = sh;
        end else begin : g_none
            assign hi = 1'b0;
        end
    endgenerate
    assign Y = (hi << K);
endmodule


// ------------------------------------------------------------
//  LOA: lower K bits = A|B, carry = A[K-1]&B[K-1]
// ------------------------------------------------------------
module loa_approx #(parameter W=8, parameter K=4, parameter UP=0)(
    input wire [W-1:0] A, B, output wire [W:0] Y);
    localparam [W:0] MASK = {(W+1){1'b1}} >> (W + 1 - K);
    localparam [W:0] TOP  = MASK ^ (MASK >> 1);
    localparam N = W - K;
    wire [W:0] A1 = {1'b0, A};
    wire [W:0] B1 = {1'b0, B};
    wire [W:0] lo = (A1 | B1) & MASK;
    wire carry_approx = |((A1 & B1) & TOP);
    wire [W:0] hi;
    generate
        if (N > 0) begin : g_ex
            wire [N:0] sh;
            ex_upper #(.N(N), .UP(UP)) u (.a(A[W-1:K]), .b(B[W-1:K]),
                                          .cin(carry_approx), .s(sh));
            assign hi = sh;
        end else begin : g_none
            assign hi = carry_approx;
        end
    endgenerate
    assign Y = (hi << K) | lo;
endmodule


// ------------------------------------------------------------
//  ETAI: lower bits = A^B from bit K-1 down; at the first
//  position where both bits are 1, that bit and all lower bits
//  are set to 1. No carry into the exact part.
// ------------------------------------------------------------
module etai_approx #(parameter W=8, parameter K=4, parameter UP=0)(
    input wire [W-1:0] A, B, output wire [W:0] Y);
    localparam [W:0] MASK = {(W+1){1'b1}} >> (W + 1 - K);
    localparam N = W - K;

    integer i, j;
    reg found;
    reg [W:0] A1, B1, g, lo;

    always @(*) begin
        A1 = {1'b0, A};
        B1 = {1'b0, B};
        g  = A1 & B1;
        lo = (A1 ^ B1) & MASK;
        found = 1'b0;
        for (i = W - 1; i >= 0; i = i - 1) begin
            if (i < K && !found && g[i]) begin
                found = 1'b1;
                for (j = 0; j < W; j = j + 1)
                    if (j <= i) lo[j] = 1'b1;
            end
        end
    end

    wire [W:0] hi;
    generate
        if (N > 0) begin : g_ex
            wire [N:0] sh;
            ex_upper #(.N(N), .UP(UP)) u (.a(A[W-1:K]), .b(B[W-1:K]),
                                          .cin(1'b0), .s(sh));
            assign hi = sh;
        end else begin : g_none
            assign hi = 1'b0;
        end
    endgenerate
    assign Y = (hi << K) | lo;
endmodule