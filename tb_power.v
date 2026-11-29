`timescale 1ns/1ps
// ============================================================
//  Power testbench for power_top (one design per run).
//  Change ONLY W, K and DESIGN:
//   0=AxPPA-BK 1=AxPPA-KS 2=AxPPA-LF 3=AxPPA-SK
//   4=Copy 5=ETAI 6=LOA 7=Trunc 8=Exact (baseline)
//   9..12 = exact BK/KS/LF/SK (same-topology baselines)
//  Runs 100,000 random operand pairs (LFSR) after reset.
// ============================================================
module tb_power;
    parameter W      = 16;
    parameter K      = 8;
    parameter DESIGN = 2;
    parameter UPPER  = 0;     // upper adder of Copy/ETAI/LOA/Trunc: 0='+', 1=BK 2=KS 3=LF 4=SK
    parameter N      = 100000;     // number of random operations

    reg  clk = 1'b0;
    reg  rst = 1'b1;
    wire out;

    power_top #(.W(W), .K(K), .DESIGN(DESIGN), .UPPER(UPPER)) dut (
        .clk(clk), .rst(rst), .out(out)
    );

    always #5 clk = ~clk;          // 100 MHz in simulation

    initial begin
        repeat (4) @(posedge clk);
        rst = 1'b0;
        repeat (N) @(posedge clk);
        $display("Done: W=%0d K=%0d DESIGN=%0d, %0d operations", W, K, DESIGN, N);
        $finish;
    end
endmodule