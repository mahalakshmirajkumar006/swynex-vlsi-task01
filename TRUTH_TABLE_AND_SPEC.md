# Logic Specification & Truth Table — Simulated Digital Controller

**Organization:** Swynex Technologies — VLSI Design Internship  
**Task:** Curriculum V2 / Task 01 — *Specify logic*  
**Data Notice:** All inputs and identifiers (`T01`–`T16`, `S01`–`S06`) are **synthetic / fictional practice data**. No real client, customer, credential, or personal data is used.

---

## 1. Input Assumptions & Data Dictionary

Assumptions recorded **before** performing any transformation on `original_inputs/practice-data.csv`:

| Field | Type / Width | Domain / Unit | Example | Meaning | Handling Policy |
|---|---|---|---|---|---|
| `case_id` | Text string | `T01`–`T16` (supplied), `S01`–`S06` (synthetic) | `T01` | Synthetic identifier | Preserve strictly as text; never convert to number |
| `reset` | 1-bit binary logic | `{0, 1}` (dimensionless logic level) | `0` | Active-high control reset | Reject missing/empty or non-`{0,1}` values; **do not** coerce blanks to `0` |
| `enable` | 1-bit binary logic | `{0, 1}` (dimensionless logic level) | `0` | Active-high functional enable | Reject missing/empty or non-`{0,1}` values; **do not** coerce blanks to `0` |
| `input_a` | 1-bit binary logic | `{0, 1}` (dimensionless logic level) | `0` | Logic operand A | Reject missing/empty or non-`{0,1}` values; **do not** coerce blanks to `0` |
| `input_b` | 1-bit binary logic | `{0, 1}` (dimensionless logic level) | `0` | Logic operand B | Reject missing/empty or non-`{0,1}` values; **do not** coerce blanks to `0` |
| `expected_output` | 1-bit binary logic | `{0, 1}` (dimensionless logic level) | `0` | Expected controller output `Y` | Used strictly as golden reference for comparison |

**Pre-processing invariants:**
- The supplied `practice-data.csv` contains exactly **16 records** covering all $2^4 = 16$ input combinations of `(reset, enable, input_a, input_b)` with **0 missing values** and **0 duplicate IDs**.
- Missing/empty fields and values outside `{0, 1}` (e.g., `""`, `2`, `X`) are **never silently replaced** with defaults; the validator raises an explicit error code (`ERROR_MISSING_INPUT` or `ERROR_CONSTRAINT_VIOLATION`).

---

## 2. Clock, Reset, and Enable Assumptions

Because `practice-data.csv` specifies a 16-row truth table over `(reset, enable, input_a, input_b)` with no clock or `prev_output` column, both the **reference combinational contract** and the **companion synchronous RTL contract** are explicitly defined below:

1. **Clock (`clk`) — for synchronous controller integration (`digital_controller_sync`):**
   - Single clock domain; **positive-edge triggered** (`posedge clk`).
   - Nominal reference period (documentation assumption): `T_clk = 10 ns` (`f_clk = 100 MHz`), 50% duty cycle.
   - All inputs (`reset`, `enable`, `input_a`, `input_b`) are assumed **synchronous** to `clk`, meeting setup (`t_su`) and hold (`t_h`) requirements before each rising edge.
   - Output `output_y` updates **1 clock cycle** after the sampling rising edge (registered output `D` flip-flop, eliminating combinational glitches).
   - For the **pure combinational interpretation** (`digital_controller_comb`), output `output_y` responds immediately to input changes (zero clock-cycle latency) and matches the 16-row CSV table directly.

2. **Reset (`reset`):**
   - **Polarity:** **Active-high** (`reset = 1` asserts reset; `reset = 0` is normal operation).
   - **Priority:** **Highest priority** — overrides `enable`, `input_a`, and `input_b` unconditionally (`reset = 1` always produces `output_y = 0`).
   - **Type:** **Synchronous reset** sampled on `posedge clk` (recommended for deterministic timing, glitch immunity, and standard cell/FPGA friendliness).
   - **Power-on / Reset assertion rule:** Hold `reset = 1` for at least **2 consecutive rising clock edges** at startup to guarantee a known `output_y = 0` state.
   - **Deassertion rule:** Deassert `reset` (`1 -> 0`) synchronously to `clk` so recovery/removal timing is satisfied.
   - *Design note on asynchronous reset:* An asynchronous active-high reset (`always @(posedge clk or posedge reset)`) would yield the same steady-state truth table while immediately clearing `output_y` to `0` without waiting for a clock edge. Synchronous reset is selected as the primary assumption; asynchronous reset is documented as an alternative option in Section 7.

3. **Enable (`enable`):**
   - **Polarity:** **Active-high** (`enable = 1` enables logic evaluation; `enable = 0` disables output).
   - **Behavior when `enable = 0` (critical specification choice):** In `practice-data.csv`, rows `T01`–`T04` specify `expected_output = 0` for all `(input_a, input_b)` combinations when `reset = 0, enable = 0`, including `T04 (0, 0, 1, 1 -> 0)`. Therefore, `enable = 0` **forces (gates) `output_y = 0`** rather than holding the previous output value.

---

## 3. Complete Truth Table (16 Rows — Matches `practice-data.csv`)

| `case_id` | Minterm | `reset` | `enable` | `input_a` | `input_b` | `expected_output` (`Y`) | Functional State / Priority Rule |
|---|---:|:---:|:---:|:---:|:---:|:---:|---|
| `T01` | $m_0$ | 0 | 0 | 0 | 0 | **0** | Disabled (`enable=0` forces output low) |
| `T02` | $m_1$ | 0 | 0 | 0 | 1 | **0** | Disabled (`enable=0` forces output low) |
| `T03` | $m_2$ | 0 | 0 | 1 | 0 | **0** | Disabled (`enable=0` forces output low) |
| `T04` | $m_3$ | 0 | 0 | 1 | 1 | **0** | Disabled (`enable=0` forces output low) |
| `T05` | $m_4$ | 0 | 1 | 0 | 0 | **0** | Enabled AND (`0 & 0 = 0`) |
| `T06` | $m_5$ | 0 | 1 | 0 | 1 | **0** | Enabled AND (`0 & 1 = 0`) |
| `T07` | $m_6$ | 0 | 1 | 1 | 0 | **0** | Enabled AND (`1 & 0 = 0`) |
| `T08` | $m_7$ | 0 | 1 | 1 | 1 | **1** | **Enabled AND (`1 & 1 = 1`) — sole asserted state** |
| `T09` | $m_8$ | 1 | 0 | 0 | 0 | **0** | Active-high reset asserted (forces `0`) |
| `T10` | $m_9$ | 1 | 0 | 0 | 1 | **0** | Active-high reset asserted (forces `0`) |
| `T11` | $m_{10}$ | 1 | 0 | 1 | 0 | **0** | Active-high reset asserted (forces `0`) |
| `T12` | $m_{11}$ | 1 | 0 | 1 | 1 | **0** | Active-high reset asserted (forces `0`) |
| `T13` | $m_{12}$ | 1 | 1 | 0 | 0 | **0** | Active-high reset overrides enable (`1` ignored) |
| `T14` | $m_{13}$ | 1 | 1 | 0 | 1 | **0** | Active-high reset overrides enable (`1` ignored) |
| `T15` | $m_{14}$ | 1 | 1 | 1 | 0 | **0** | Active-high reset overrides enable (`1` ignored) |
| `T16` | $m_{15}$ | 1 | 1 | 1 | 1 | **0** | Active-high reset overrides enable & inputs (`0`) |

### Compact Priority Truth Table (with Don't-Cares `X`)

| Priority | `reset` | `enable` | `input_a` | `input_b` | `output_y` | Description |
|:---:|:---:|:---:|:---:|:---:|:---:|---|
| 1 (Highest) | `1` | `X` | `X` | `X` | **`0`** | Active-high reset forces output to `0` |
| 2 | `0` | `0` | `X` | `X` | **`0`** | Controller disabled; output gated to `0` |
| 3 | `0` | `1` | `0` | `X` | **`0`** | AND operand A is `0` |
| 3 | `0` | `1` | `1` | `0` | **`0`** | AND operand B is `0` |
| 4 | `0` | `1` | `1` | `1` | **`1`** | Active & enabled AND assertion |

---

## 4. Boolean Algebra & Karnaugh Map

### Canonical Sum-of-Products (SOP)
Only minterm $m_7$ (`0111`) evaluates to `1`:

$$Y(\text{reset}, \text{enable}, a, b) = \sum m(7) = \overline{\text{reset}} \cdot \text{enable} \cdot a \cdot b$$

### Canonical Product-of-Sums (POS)
$$Y(\text{reset}, \text{enable}, a, b) = \prod M(0,1,2,3,4,5,6,8,9,10,11,12,13,14,15)$$

Minimized POS (equivalent by De Morgan / distributive law):

$$Y = (\overline{\text{reset}}) \cdot (\text{enable}) \cdot (a) \cdot (b)$$

### 4-Variable Karnaugh Map (Rows: `reset enable`, Columns: `input_a input_b`, Gray code)

| `reset enable` \ `a b` | `00` | `01` | `11` | `10` |
|:---:|:---:|:---:|:---:|:---:|
| **`00`** | 0 | 0 | 0 | 0 |
| **`01`** | 0 | 0 | **1** | 0 |
| **`11`** | 0 | 0 | 0 | 0 |
| **`10`** | 0 | 0 | 0 | 0 |

- Only a single isolated `1` exists at cell `(01, 11)` — no larger prime implicant grouping is possible.
- **Minimal implementation:** 1 inverter (`NOT reset`) + 1 four-input `AND` gate (or three cascaded 2-input `AND` gates), plus 1 optional D flip-flop for the synchronous registered version.

---

## 5. Architecture & Timing Diagrams

### Logic Block Diagram

```mermaid
flowchart LR
    R["reset (active-high)"] --> INV["NOT"]
    INV --> AND4["4-Input AND"]
    E["enable (active-high)"] --> AND4
    A["input_a"] --> AND4
    B["input_b"] --> AND4
    AND4 -->|"combinational_y"| DFF["D Flip-Flop (optional sync stage)"]
    CLK["clk (posedge)"] --> DFF
    DFF -->|"output_y (1-cycle registered)"| OUT["Output Y"]
```

### Synchronous Timing Diagram (Active-High Synchronous Reset, `posedge clk`)

Each column represents one clock cycle sampled on the rising edge `^`:

```text
Cycle    :   C0    C1    C2    C3    C4    C5    C6    C7
clk      : _/‾‾\_/‾‾\_/‾‾\_/‾‾\_/‾‾\_/‾‾\_/‾‾\_/‾‾\_
reset    : ‾‾‾‾‾‾\________________/‾‾‾‾‾\__________   (high in C0, C4)
enable   : ______/‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾\__________   (low in C0, C5+)
input_a  : ______/‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾
input_b  : ____________/‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾
comb_y   : ____________/‾‾‾‾‾\_____________________   (1 in C2, C3 only)
sync_y   : __________________/‾‾‾‾‾\_______________   (1 after C2, C3 edges;
                                                       clears to 0 on C4 reset edge)
```

*Cycle key:*
- `C0`: Reset active (`reset=1`) → `sync_y` forced to `0`.
- `C1`: `reset=0, enable=1, a=1, b=0` → `comb_y=0`, `sync_y=0`.
- `C2`: `reset=0, enable=1, a=1, b=1` → `comb_y=1`, `sync_y` becomes `1` after C2 `posedge clk`.
- `C3`: `reset=0, enable=1, a=1, b=1` → `comb_y=1`, `sync_y` stays `1`.
- `C4`: `reset=1, enable=1, a=1, b=1` → **reset overrides**; `sync_y` clears to `0` after C4 `posedge clk`.
- `C5`: `reset=0, enable=0, a=1, b=1` → **disabled forces `0`**; `sync_y` remains `0`.

---

## 6. Constraints & Limitations

1. **No stateful hold requirement in dataset:** Because `practice-data.csv` has no previous-state column, `enable=0` is unambiguously specified as forcing `0`. If a downstream controller requires *hold-last-value* behavior on `enable=0`, the RTL must be extended with a `else if (enable)` retention branch and a state-transition table must be added.
2. **2-state binary model:** The CSV specification defines strict `{0, 1}` logic levels. Unknown (`X`), high-impedance (`Z`), metastability, and multi-bit bus inputs are rejected during validation.
3. **Idealized timing:** Propagation delay, wire capacitance, setup/hold violation windows, clock skew, and power-rail noise are outside the scope of this functional specification.
4. **Reset style assumption:** Synchronous active-high reset is assumed for clocked operation; if the target ASIC/FPGA requires asynchronous or active-low (`rst_n`) reset, polarity and sensitivity must be adapted at integration time.
5. **Local tool limitation:** No Verilog simulator (`iverilog`, `verilator`, Questa, VCS) was installed in the local execution environment; therefore, automated validation was executed with a zero-dependency **Windows PowerShell 5.1** behavioral validator (`scripts/validate_logic.ps1`). Companion Verilog-2001 RTL and a self-checking testbench are included under `rtl/` for reviewers wishing to run HDL simulation externally.
