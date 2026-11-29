`timescale 1ns/1ps
// ============================================================
//  Automatic K sweep: AxPPA-BK/KS/LF/SK, Copy, ETAI, LOA, Trunc
//  Change ONLY W (W <= 63). Sweeps K = 0..W in one run.
//  Design index d: 0=BK 1=KS 2=LF 3=SK 4=COPY 5=ETAI 6=LOA 7=Trunc
// ============================================================
module tb_axppa_sweep;

    parameter W = 8;
    parameter N = 100000;
    localparam ND = 8;                        // number of designs
    localparam NK = W + 1;                    // K = 0..W
    localparam NT = ND * NK;                  // total (K,design) pairs

    reg [W-1:0] A, B;

    // One (W+1)-bit slice per (K, design): index = k*ND + d
    wire [NT*(W+1)-1:0] Yall;

    genvar k;
    generate for (k = 0; k <= W; k = k + 1) begin : SWEEP
        wire [W:0] y_bk, y_ks, y_lf, y_sk, y_copy, y_etai, y_loa, y_trunc;

        axppa_bk     #(W,k)                   u_bk   (A, B, y_bk);
        axppa_ks     #(W,k)                   u_ks   (A, B, y_ks);
        axppa_lf     #(W,k)                   u_lf   (A, B, y_lf);
        axppa_sk     #(W,k)                   u_sk   (A, B, y_sk);
        copy_approx  #(.W(W),.K(k),.UP(0))    u_copy (A, B, y_copy);
        etai_approx  #(.W(W),.K(k),.UP(0))    u_etai (A, B, y_etai);
        loa_approx   #(.W(W),.K(k),.UP(0))    u_loa  (A, B, y_loa);
        trunc_approx #(.W(W),.K(k),.UP(0))    u_trunc(A, B, y_trunc);

        assign Yall[(k*ND+0)*(W+1) +: (W+1)] = y_bk;
        assign Yall[(k*ND+1)*(W+1) +: (W+1)] = y_ks;
        assign Yall[(k*ND+2)*(W+1) +: (W+1)] = y_lf;
        assign Yall[(k*ND+3)*(W+1) +: (W+1)] = y_sk;
        assign Yall[(k*ND+4)*(W+1) +: (W+1)] = y_copy;
        assign Yall[(k*ND+5)*(W+1) +: (W+1)] = y_etai;
        assign Yall[(k*ND+6)*(W+1) +: (W+1)] = y_loa;
        assign Yall[(k*ND+7)*(W+1) +: (W+1)] = y_trunc;
    end endgenerate

    // ---------------- statistics storage ----------------
    integer     i, idx, kk, d;
    reg  [63:0] exact_sum, approx_sum, abs_err, wce [0:NT-1];
    integer     mred_n  [0:NT-1];
    integer     err_cnt [0:NT-1];
    real        abs_error_sum      [0:NT-1];
    real        relative_error_sum [0:NT-1];
    real        mae_v, mred_v, er_v, err_r, exact_r;
    reg [8*10-1:0] name;

    initial begin
        for (idx = 0; idx < NT; idx = idx + 1) begin
            abs_error_sum[idx]      = 0.0;
            relative_error_sum[idx] = 0.0;
            mred_n[idx]  = 0;
            err_cnt[idx] = 0;
            wce[idx]     = 64'd0;
        end

        for (i = 0; i < N; i = i + 1) begin
            A = {$random, $random};
            B = {$random, $random};
            #1;                                  // let every DUT settle
            exact_sum = {1'b0, A} + {1'b0, B};
            exact_r   = exact_sum;

            for (idx = 0; idx < NT; idx = idx + 1) begin
                approx_sum = Yall[idx*(W+1) +: (W+1)];
                abs_err = (exact_sum >= approx_sum) ? (exact_sum - approx_sum)
                                                    : (approx_sum - exact_sum);
                err_r = abs_err;
                abs_error_sum[idx] = abs_error_sum[idx] + err_r;
                if (abs_err != 0)   err_cnt[idx] = err_cnt[idx] + 1;
                if (abs_err > wce[idx]) wce[idx] = abs_err;
                if (exact_sum != 0) begin
                    relative_error_sum[idx] = relative_error_sum[idx] + err_r / exact_r;
                    mred_n[idx] = mred_n[idx] + 1;
                end
            end
        end

        // ---------------- report ----------------
        for (kk = 0; kk <= W; kk = kk + 1) begin
            $display("");
            $display("W = %0d, K = %0d, N = %0d", W, kk, N);
            $display("Design       MAE            MRED(%%)        ER(%%)     WCE");
            $display("--------------------------------------------------------------");
            for (d = 0; d < ND; d = d + 1) begin
                idx    = kk*ND + d;
                mae_v  = abs_error_sum[idx] / N;
                mred_v = (mred_n[idx] != 0) ? relative_error_sum[idx] / mred_n[idx] : 0.0;
                er_v   = 100.0 * err_cnt[idx] / N;
                case (d)
                    0: name = "AxPPA-BK";
                    1: name = "AxPPA-KS";
                    2: name = "AxPPA-LF";
                    3: name = "AxPPA-SK";
                    4: name = "COPY";
                    5: name = "ETAI";
                    6: name = "LOA";
                    default: name = "Trunc";
                endcase
                $display("%-12s %-14.6f %-14.8f %-9.4f %0d",
                         name, mae_v, 100.0*mred_v, er_v, wce[idx]);
            end
        end

        // ---------------- CSV block for plotting ----------------
        $display("");
        $display("CSV,W,K,design,MAE,MRED_pct,ER_pct,WCE");
        for (kk = 0; kk <= W; kk = kk + 1)
            for (d = 0; d < ND; d = d + 1) begin
                idx    = kk*ND + d;
                mae_v  = abs_error_sum[idx] / N;
                mred_v = (mred_n[idx] != 0) ? relative_error_sum[idx] / mred_n[idx] : 0.0;
                er_v   = 100.0 * err_cnt[idx] / N;
                case (d)
                    0: name = "AxPPA-BK";
                    1: name = "AxPPA-KS";
                    2: name = "AxPPA-LF";
                    3: name = "AxPPA-SK";
                    4: name = "COPY";
                    5: name = "ETAI";
                    6: name = "LOA";
                    default: name = "Trunc";
                endcase
                $display("CSV,%0d,%0d,%0s,%f,%f,%f,%0d",
                         W, kk, name, mae_v, 100.0*mred_v, er_v, wce[idx]);
            end
        $finish;
    end
endmodule