// ------------------------------------------------------------
//  Exact baselines for the power comparison (same ports as the
//  approximate adders: A, B, Y with Y = W+1 bits)
//  exact_add : plain A + B   (the tool picks the adder)
//  exact_bk / exact_ks / exact_lf / exact_sk :
//      exact adder built as an explicit prefix network
//      (same topology as the matching AxPPA, with K = 0)
// ------------------------------------------------------------
module exact_bk #(parameter W=16)(input wire [W-1:0] A, B, output wire [W:0] Y);
    pp_add #(.N(W), .TOPO(0)) u (.a(A), .b(B), .cin(1'b0), .s(Y));
endmodule

module exact_ks #(parameter W=16)(input wire [W-1:0] A, B, output wire [W:0] Y);
    pp_add #(.N(W), .TOPO(1)) u (.a(A), .b(B), .cin(1'b0), .s(Y));
endmodule

module exact_lf #(parameter W=16)(input wire [W-1:0] A, B, output wire [W:0] Y);
    pp_add #(.N(W), .TOPO(2)) u (.a(A), .b(B), .cin(1'b0), .s(Y));
endmodule

module exact_sk #(parameter W=16)(input wire [W-1:0] A, B, output wire [W:0] Y);
    pp_add #(.N(W), .TOPO(3)) u (.a(A), .b(B), .cin(1'b0), .s(Y));
endmodule