# Verilog-Approximate-parallel-prefix-adders
Verilog HDL implementation and verification of Approximate Parallel Prefix Adders in Vivado replicating IEEE research literature.

## 🗂️ Repository Files
* **`axppa_design.v`** – RTL module for the Approximate Parallel Prefix Adder (W-bit width, K-bit approximation configuration, `[BK / KS / LF / SK]` prefix structure).
* **`exact_baseline.v`** – Exact parallel prefix adder baseline used as a reference for functional and accuracy comparison.
* **`axppa_testbench.v`** – Behavioral simulation testbench comparing `axppa_design.v` outputs against `exact_baseline.v`.
* **`power_top.v`** – Top-level wrapper module prepared for Vivado synthesis and power estimation.
* **`tb_power.v`** – Stimulus testbench for generating switching activity for power analysis.

## 📊 Verification & Results
* **Configuration:** `[e.g., W = 16-bit, K = 8-bit, Ladner-Fischer / Kogge-Stone]`
* **Functional & Error Check:** `[MAE and MRED errors]`
* **Synthesis/Power Notes:** `[Power analysis using implementation result from Vivado]`
