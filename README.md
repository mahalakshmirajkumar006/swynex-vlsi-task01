# Swynex Technologies — VLSI Design Internship | Task 01: Specify Logic

**Curriculum:** V2 / Task 01 (Project-Based Learning)  
**Deliverable:** Simulated Digital Controller Logic Specification, Truth Table, Clock/Reset Assumptions, Validation Evidence, and Reproducible Workflow  
**Data Notice:** All inputs and test vectors (`T01`–`T16`, `S01`–`S06`) are **synthetic / fictional practice data**. No credentials, API keys, personal data, or real client records are included.

---

## 1. Executive Summary

Analysis of the supplied 16-row truth table (`original_inputs/practice-data.csv`) shows that **only row `T08` (`reset=0, enable=1, input_a=1, input_b=1`, minterm $m_7$)** produces `expected_output = 1`. Every other combination evaluates to `0`.

**Boolean Specification:**

$$Y = \overline{\text{reset}} \cdot \text{enable} \cdot \text{input\_a} \cdot \text{input\_b}$$

**Clock & Reset Assumptions (summary — full details in [TRUTH_TABLE_AND_SPEC.md](TRUTH_TABLE_AND_SPEC.md)):**
- **Reset (`reset`):** Active-high, highest priority (forces `output_y = 0` regardless of `enable`, `input_a`, `input_b`). Synchronous reset assumed for clocked integration (`posedge clk`); hold high for ≥ 2 rising edges at startup.
- **Clock (`clk`):** Single clock domain, positive-edge triggered (nominal `100 MHz` / `10 ns` period). Pure combinational mode (`digital_controller_comb`) has 0-cycle latency; registered synchronous mode (`digital_controller_sync`) updates 1 clock cycle after `posedge clk`.
- **Enable (`enable`):** Active-high. When `enable = 0`, output is **forced to `0`** (matching `T01`–`T04`), *not* held at the previous state.
- **Data Integrity:** All signal inputs must be in `{0, 1}`. Empty/missing fields and non-binary literals are explicitly rejected (`ERROR_MISSING_INPUT` / `ERROR_CONSTRAINT_VIOLATION`) — **never silently coerced to `0`**.

---

## 2. Folder Structure & Original-to-Output Workflow

Original supplied files are preserved unmodified in `original_inputs/`. All derived artifacts and synthetic edge cases live separately in `working_outputs/`, `rtl/`, and `scripts/`.

```text
swynex-vlsi-task01/
├── README.md                              # This report (overview, steps, results, limitations)
├── TRUTH_TABLE_AND_SPEC.md                # Full 16-row truth table, K-map, Boolean eq., clock/reset spec, timing diagram
├── original_inputs/                       # Unmodified supplied practice inputs (SHA-256 logged)
│   ├── practice-data.csv                  # 16 rows x 6 fields (T01-T16)
│   ├── data-dictionary.csv                # Field names, examples, and meanings
│   └── validation-template.csv            # Original blank validation template
├── working_outputs/                       # Generated working deliverables & observed evidence
│   ├── truth-table.csv                    # Annotated 16-row truth table with minterms & PASS/FAIL
│   ├── synthetic-edge-cases.csv           # Clearly labeled SYNTHETIC_EDGE_CASE inputs (S01-S06)
│   ├── validation-results.csv             # Completed validation table (exact template schema, T01-T08)
│   ├── validation-log.txt                 # Raw execution log from scripts/validate_logic.ps1
│   └── workflow-trace.txt                 # Original-to-output SHA-256 integrity & step trace
├── rtl/                                   # Companion synthesizable Verilog-2001 HDL
│   ├── digital_controller.v               # Combinational & synchronous controller modules
│   └── tb_digital_controller.v            # Self-checking HDL testbench (for external EDA tools)
└── scripts/
    └── validate_logic.ps1                 # Zero-dependency PowerShell 5.1 validator
```

### Original-to-Output Flow

```mermaid
flowchart LR
    O1["original_inputs/practice-data.csv"] --> S["scripts/validate_logic.ps1"]
    O2["original_inputs/data-dictionary.csv"] --> S
    O3["original_inputs/validation-template.csv"] --> S
    E["working_outputs/synthetic-edge-cases.csv"] --> S
    S --> W1["working_outputs/truth-table.csv"]
    S --> W2["working_outputs/validation-results.csv"]
    S --> W3["working_outputs/validation-log.txt"]
    S --> W4["working_outputs/workflow-trace.txt"]
```

**Explanation of changes from original inputs:**
- `original_inputs/*` files were **not modified** (SHA-256 checksums recorded in `working_outputs/workflow-trace.txt`).
- `working_outputs/truth-table.csv` keeps all original fields (`case_id`, `reset`, `enable`, `input_a`, `input_b`, `expected_output`) and adds derived documentation columns (`minterm`, `observed_output`, `match_status`, `logic_state`).
- `working_outputs/synthetic-edge-cases.csv` adds 6 clearly labeled `SYNTHETIC_EDGE_CASE` rows (`S01`–`S06`) to exercise missing-field rejection, non-binary domain rejection, reset override, and active-high assertion.
- `working_outputs/validation-results.csv` uses the exact 6-column schema of `validation-template.csv` (`test_id,test_case,expected,observed,pass_fail,evidence`) expanded from 3 placeholder rows to 8 verified test cases (`T01`–`T08`).

---

## 3. Validation Summary (Observed Evidence)

Executed locally with **Windows PowerShell `5.1.26100.10068`** (`2026-12-30T20:42:14+05:30`). Full log: [working_outputs/validation-log.txt](working_outputs/validation-log.txt).

| `test_id` | `test_case` | `expected` | `observed` | `pass_fail` | `evidence` |
|---|---|---|---|---|---|
| `T01` | Normal input (`practice-data.csv` `T08`: `r=0,e=1,a=1,b=1`) | `1` | `1` | **PASS** | `validation-log.txt [2] T08 (m7): exp=1 obs=1` |
| `T02` | Missing or empty input (synthetic `S01`: `r=0,e=,a=1,b=1`) | `ERROR_MISSING_INPUT` | `ERROR_MISSING_INPUT` | **PASS** | `validation-log.txt [3] S01: empty enable rejected without coercion to 0` |
| `T03` | Constraint violation (synthetic `S02`: `r=0,e=1,a=2,b=1`) | `ERROR_CONSTRAINT_VIOLATION` | `ERROR_CONSTRAINT_VIOLATION` | **PASS** | `validation-log.txt [3] S02: non-binary input_a=2 outside {0,1} rejected` |
| `T04` | Non-binary literal violation (synthetic `S03`: `r=X,e=1,a=1,b=0`) | `ERROR_CONSTRAINT_VIOLATION` | `ERROR_CONSTRAINT_VIOLATION` | **PASS** | `validation-log.txt [3] S03: literal reset=X rejected in strict 2-state CSV mode` |
| `T05` | Trailing missing field (synthetic `S04`: `r=0,e=1,a=1,b=`) | `ERROR_MISSING_INPUT` | `ERROR_MISSING_INPUT` | **PASS** | `validation-log.txt [3] S04: blank input_b rejected without silent replacement` |
| `T06` | Active-high reset override (`T16` & sync cycle `C5`: `r=1,e=1,a=1,b=1`) | `0` | `comb=0;sync=0` | **PASS** | `validation-log.txt [2] T16 & [4] C5: prev_y=1 cleared to 0 on reset edge` |
| `T07` | Disabled output gating (`T04` & sync cycle `C7`: `r=0,e=0,a=1,b=1`) | `0` | `comb=0;sync=0` | **PASS** | `validation-log.txt [2] T04 & [4] C7: prev_y=1 cleared to 0 when enable=0` |
| `T08` | Exhaustive 16-row regression (`practice-data.csv` `T01`–`T16`) | `16/16 MATCH (0 mismatches, 0 duplicates)` | `16/16 MATCH (0 mismatches, 0 duplicates)` | **PASS** | `truth-table.csv` & `validation-log.txt [2]: sole asserted minterm m7 (T08)` |

**Result:** `8 / 8 PASS`, `0 FAIL` (plus `16 / 16` combinational rows and `8 / 8` synchronous clock cycles verified with `0` mismatches).

---

## 4. Tools, Setup & How to Reproduce

### Primary Validation (Zero Dependencies — Windows PowerShell 5.1+)
From the `swynex-vlsi-task01/` directory:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\validate_logic.ps1
```

This command re-verifies `original_inputs/*.csv` checksums, executes all combinational/edge-case/synchronous tests, prints the log to stdout, and regenerates all four output files under `working_outputs/`.

### Optional HDL Simulation (Companion Verilog-2001 Files)
If you have [Icarus Verilog](https://steveicarus.github.io/iverilog/) (or EDA Playground / Questa / VCS) installed:

```bash
iverilog -o sim.out rtl/digital_controller.v rtl/tb_digital_controller.v
vvp sim.out
```

*Note:* The Verilog simulation was **not** executed locally because no HDL simulator was installed in this environment. All reported `PASS` statuses strictly reflect observed output from `scripts/validate_logic.ps1`.

---

## 5. Limitations

1. **No HDL simulator installed locally:** Local evidence is generated by a cycle-accurate PowerShell behavioral model (`scripts/validate_logic.ps1`); gate-level timing, setup/hold violations, and synthesis reports are not executed here.
2. **Disable semantics assumption:** Because `practice-data.csv` has no previous-state column, `enable = 0` is strictly specified as forcing `output_y = 0` (not retaining the prior value).
3. **2-state binary input contract:** Only `{0, 1}` are accepted in CSV inputs; multi-bit buses, `X`/`Z`, and analog/glitch behavior are out of scope.
4. **Reset style:** Active-high synchronous reset is chosen as the primary clocked assumption; if a target board/ASIC requires active-low or asynchronous reset, adapt `rtl/digital_controller.v` accordingly.

---

## 6. Submission Checklist

- [x] Truth table present ([TRUTH_TABLE_AND_SPEC.md](TRUTH_TABLE_AND_SPEC.md) & [working_outputs/truth-table.csv](working_outputs/truth-table.csv)).
- [x] Clock/reset assumptions explicitly documented (polarity, priority, sync/async note, enable behavior, timing diagram).
- [x] Working files open cleanly; original inputs (`original_inputs/`) and working outputs (`working_outputs/`) are clearly separated and identifiable with SHA-256 hashes.
- [x] README/report describes tools, steps, assumptions, workflow, and limitations.
- [x] At least 3 validation cases (8 total: normal, missing input, constraint violations, reset override, disable gating, 16/16 regression) include expected result, observed result, pass/fail, and real observed evidence.
- [x] Inputs, assumptions, setup, and exact reproduction command documented.
- [x] No passwords, API keys, personal info, or confidential records included; all synthetic data labeled `SYNTHETIC_EDGE_CASE` / fictional practice data.
- [x] Every `PASS` status is strictly backed by observed execution evidence (`validation-log.txt`).
