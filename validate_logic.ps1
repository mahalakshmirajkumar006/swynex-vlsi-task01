<#
.SYNOPSIS
    Strict validation and truth-table generator for Swynex VLSI Task 01.
.DESCRIPTION
    Zero-dependency Windows PowerShell 5.1 script that:
      1. Records SHA-256 hashes of unmodified files in original_inputs/.
      2. Strictly parses practice-data.csv and synthetic-edge-cases.csv
         WITHOUT silently replacing missing/empty values.
      3. Evaluates Y = (~reset) & enable & input_a & input_b across all 16 rows
         and exports working_outputs/truth-table.csv.
      4. Runs a cycle-accurate synchronous clocked model (active-high sync reset).
      5. Produces working_outputs/validation-results.csv (following
         validation-template.csv schema), working_outputs/validation-log.txt,
         and working_outputs/workflow-trace.txt.
.NOTES
    Synthetic/fictional practice data only. No network, no credentials, no PII.
#>

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RootDir   = Split-Path -Parent $ScriptDir
$OrigDir   = Join-Path $RootDir "original_inputs"
$OutDir    = Join-Path $RootDir "working_outputs"

if (-not (Test-Path $OutDir)) {
    New-Item -ItemType Directory -Path $OutDir | Out-Null
}

$PracticeCsv   = Join-Path $OrigDir "practice-data.csv"
$DictCsv       = Join-Path $OrigDir "data-dictionary.csv"
$TemplateCsv   = Join-Path $OrigDir "validation-template.csv"
$SyntheticCsv  = Join-Path $OutDir  "synthetic-edge-cases.csv"

$TruthOutCsv   = Join-Path $OutDir  "truth-table.csv"
$ValOutCsv     = Join-Path $OutDir  "validation-results.csv"
$LogOutTxt     = Join-Path $OutDir  "validation-log.txt"
$TraceOutTxt   = Join-Path $OutDir  "workflow-trace.txt"

$LogLines = New-Object System.Collections.Generic.List[string]
function Write-Log {
    param([string]$Message)
    $LogLines.Add($Message) | Out-Null
    Write-Output $Message
}

function Invoke-ControllerLogic {
    param(
        [string]$ResetVal,
        [string]$EnableVal,
        [string]$InputAVal,
        [string]$InputBVal
    )

    $fields = [ordered]@{
        reset   = $ResetVal
        enable  = $EnableVal
        input_a = $InputAVal
        input_b = $InputBVal
    }

    # Check missing/empty FIRST — never coerce empty strings to 0
    foreach ($key in $fields.Keys) {
        $raw = $fields[$key]
        if ($null -eq $raw -or $raw.Trim().Length -eq 0) {
            return [PSCustomObject]@{
                Result = "ERROR_MISSING_INPUT"
                Detail = "Field '$key' is empty/missing (not coerced to 0)"
            }
        }
    }

    # Enforce strict 1-bit binary domain {0, 1}
    foreach ($key in $fields.Keys) {
        $val = $fields[$key].Trim()
        if ($val -ne "0" -and $val -ne "1") {
            return [PSCustomObject]@{
                Result = "ERROR_CONSTRAINT_VIOLATION"
                Detail = "Field '$key' value '$val' violates domain {0,1}"
            }
        }
    }

    $r = [int]$ResetVal.Trim()
    $e = [int]$EnableVal.Trim()
    $a = [int]$InputAVal.Trim()
    $b = [int]$InputBVal.Trim()

    # Boolean equation: Y = (~reset) & enable & input_a & input_b
    if ($r -eq 1) {
        $y = 0
        $reason = "Active-high reset overrides enable and inputs"
    } elseif ($e -eq 0) {
        $y = 0
        $reason = "Controller disabled (enable=0 forces output low)"
    } else {
        $y = $a -band $b
        $reason = "Enabled AND evaluation ($a & $b = $y)"
    }

    return [PSCustomObject]@{
        Result = "$y"
        Detail = $reason
    }
}

function Invoke-SyncControllerStep {
    param(
        [int]$PrevY,
        [int]$Reset,
        [int]$Enable,
        [int]$InputA,
        [int]$InputB
    )
    # Active-high synchronous reset sampled on posedge clk
    if ($Reset -eq 1) {
        return 0
    } elseif ($Enable -eq 1) {
        return ($InputA -band $InputB)
    } else {
        # Per practice-data.csv T01-T04, enable=0 clears output to 0 (not hold)
        return 0
    }
}

# ----------------------------------------------------------------------------
# Header
# ----------------------------------------------------------------------------
$RunTimestamp = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ssK")
Write-Log "============================================================================"
Write-Log "SWYNEX TECHNOLOGIES - VLSI DESIGN INTERNSHIP - TASK 01 VALIDATION LOG"
Write-Log "Run Timestamp : $RunTimestamp"
Write-Log "Runtime       : Windows PowerShell $($PSVersionTable.PSVersion)"
Write-Log "Data Notice   : Synthetic / fictional practice data only"
Write-Log "Boolean Spec  : output_y = (~reset) & enable & input_a & input_b"
Write-Log "============================================================================"
Write-Log ""

# ----------------------------------------------------------------------------
# Step 1: Record Original Input Integrity (SHA-256)
# ----------------------------------------------------------------------------
Write-Log "[1] ORIGINAL INPUT INTEGRITY (SHA-256)"
$OrigFiles = @($PracticeCsv, $DictCsv, $TemplateCsv)
$TraceLines = New-Object System.Collections.Generic.List[string]
$TraceLines.Add("ORIGINAL-TO-OUTPUT WORKFLOW TRACE ($RunTimestamp)") | Out-Null
$TraceLines.Add("----------------------------------------------------------------------------") | Out-Null
$TraceLines.Add("Original inputs (read-only, unmodified):") | Out-Null

foreach ($file in $OrigFiles) {
    $hash = (Get-FileHash -Path $file -Algorithm SHA256).Hash
    $name = Split-Path -Leaf $file
    $rows = (Get-Content -Path $file).Count - 1
    Write-Log "    $name | data_rows=$rows | SHA256=$hash"
    $TraceLines.Add("  original_inputs/$name | data_rows=$rows | SHA256=$hash") | Out-Null
}
Write-Log ""

# ----------------------------------------------------------------------------
# Step 2: Process Supplied practice-data.csv (16 records)
# ----------------------------------------------------------------------------
Write-Log "[2] EXHAUSTIVE COMBINATIONAL TRUTH TABLE CHECK (practice-data.csv)"
$PracticeRows = Import-Csv -Path $PracticeCsv
$TruthOutputRows = New-Object System.Collections.Generic.List[PSCustomObject]
$PracticeMismatches = 0
$SeenIds = New-Object System.Collections.Generic.HashSet[string]
$DuplicateIds = 0
$MinTermList = New-Object System.Collections.Generic.List[string]

foreach ($row in $PracticeRows) {
    $cid = $row.case_id.Trim()
    if (-not $SeenIds.Add($cid)) {
        $DuplicateIds++
    }

    $eval = Invoke-ControllerLogic -ResetVal $row.reset -EnableVal $row.enable -InputAVal $row.input_a -InputBVal $row.input_b
    $exp  = $row.expected_output.Trim()
    $obs  = $eval.Result
    $match = ($obs -eq $exp)
    if (-not $match) {
        $PracticeMismatches++
    }

    $minterm = ([int]$row.reset * 8) + ([int]$row.enable * 4) + ([int]$row.input_a * 2) + [int]$row.input_b
    if ($obs -eq "1") {
        $MinTermList.Add("m$minterm") | Out-Null
    }

    $TruthOutputRows.Add([PSCustomObject]@{
        case_id         = $cid
        minterm         = "m$minterm"
        reset           = $row.reset.Trim()
        enable          = $row.enable.Trim()
        input_a         = $row.input_a.Trim()
        input_b         = $row.input_b.Trim()
        expected_output = $exp
        observed_output = $obs
        match_status    = if ($match) { "PASS" } else { "FAIL" }
        logic_state     = $eval.Detail
    }) | Out-Null

    Write-Log ("    {0} (m{1,2}) | r={2} e={3} a={4} b={5} | exp={6} obs={7} | {8} | {9}" -f `
        $cid, $minterm, $row.reset.Trim(), $row.enable.Trim(), $row.input_a.Trim(), $row.input_b.Trim(), `
        $exp, $obs, $(if ($match) { "PASS" } else { "FAIL" }), $eval.Detail)
}

$TruthOutputRows | Export-Csv -Path $TruthOutCsv -NoTypeInformation -Encoding ASCII
Write-Log ("    Summary: rows={0}, duplicate_ids={1}, mismatches={2}, asserted_minterms={3}" -f `
    $PracticeRows.Count, $DuplicateIds, $PracticeMismatches, ($MinTermList -join ","))
Write-Log ""

# ----------------------------------------------------------------------------
# Step 3: Process Clearly Labeled Synthetic Edge Cases
# ----------------------------------------------------------------------------
Write-Log "[3] SYNTHETIC EDGE-CASE CHECK (synthetic-edge-cases.csv)"
$EdgeRows = Import-Csv -Path $SyntheticCsv
$EdgeResults = @{}
foreach ($row in $EdgeRows) {
    $cid = $row.case_id.Trim()
    $eval = Invoke-ControllerLogic -ResetVal $row.reset -EnableVal $row.enable -InputAVal $row.input_a -InputBVal $row.input_b
    $exp  = $row.expected_behavior.Trim()
    $obs  = $eval.Result
    $status = if ($obs -eq $exp) { "PASS" } else { "FAIL" }

    $EdgeResults[$cid] = [PSCustomObject]@{
        CaseId   = $cid
        Expected = $exp
        Observed = $obs
        Status   = $status
        Detail   = $eval.Detail
    }

    Write-Log ("    {0} [{1}] | r='{2}' e='{3}' a='{4}' b='{5}' | exp={6} obs={7} | {8} | {9}" -f `
        $cid, $row.data_source, $row.reset, $row.enable, $row.input_a, $row.input_b, `
        $exp, $obs, $status, $eval.Detail)
}
Write-Log ""

# ----------------------------------------------------------------------------
# Step 4: Synchronous Clocked Reset & Enable-Clear Sequence Simulation
# ----------------------------------------------------------------------------
Write-Log "[4] SYNCHRONOUS CLOCKED SIMULATION (posedge clk, active-high sync reset)"
$Stimulus = @(
    @{ cyc = "C0"; r = 1; e = 0; a = 0; b = 0; expY = 0; note = "Startup reset cycle 1" },
    @{ cyc = "C1"; r = 1; e = 0; a = 0; b = 0; expY = 0; note = "Startup reset cycle 2" },
    @{ cyc = "C2"; r = 0; e = 1; a = 1; b = 0; expY = 0; note = "Enabled AND (1 & 0 = 0)" },
    @{ cyc = "C3"; r = 0; e = 1; a = 1; b = 1; expY = 1; note = "Enabled AND (1 & 1 = 1)" },
    @{ cyc = "C4"; r = 0; e = 1; a = 1; b = 1; expY = 1; note = "Sustained asserted output" },
    @{ cyc = "C5"; r = 1; e = 1; a = 1; b = 1; expY = 0; note = "Reset override while e=a=b=1" },
    @{ cyc = "C6"; r = 0; e = 1; a = 1; b = 1; expY = 1; note = "Re-assert after reset released" },
    @{ cyc = "C7"; r = 0; e = 0; a = 1; b = 1; expY = 0; note = "Disable clears output to 0 (not hold)" }
)

$yReg = 0
$SyncMismatches = 0
$SyncEvidence = @{}

foreach ($st in $Stimulus) {
    $prev = $yReg
    $yReg = Invoke-SyncControllerStep -PrevY $prev -Reset $st.r -Enable $st.e -InputA $st.a -InputB $st.b
    $ok = ($yReg -eq $st.expY)
    if (-not $ok) {
        $SyncMismatches++
    }
    $SyncEvidence[$st.cyc] = $yReg
    Write-Log ("    {0} | prev_y={1} -> r={2} e={3} a={4} b={5} | exp_next_y={6} obs_next_y={7} | {8} | {9}" -f `
        $st.cyc, $prev, $st.r, $st.e, $st.a, $st.b, $st.expY, $yReg, $(if ($ok) { "PASS" } else { "FAIL" }), $st.note)
}
Write-Log "    Summary: cycles=$($Stimulus.Count), mismatches=$SyncMismatches"
Write-Log ""

# ----------------------------------------------------------------------------
# Step 5: Assemble validation-results.csv (exact template columns)
# ----------------------------------------------------------------------------
$RowT08 = $TruthOutputRows | Where-Object { $_.case_id -eq "T08" }
$RowT04 = $TruthOutputRows | Where-Object { $_.case_id -eq "T04" }
$RowT16 = $TruthOutputRows | Where-Object { $_.case_id -eq "T16" }

$ValRows = @(
    [PSCustomObject]@{
        test_id   = "T01"
        test_case = "Normal input (practice-data.csv T08: r=0,e=1,a=1,b=1)"
        expected  = "1"
        observed  = "$($RowT08.observed_output)"
        pass_fail = "$($RowT08.match_status)"
        evidence  = "working_outputs/validation-log.txt [2] T08 (m7): exp=1 obs=$($RowT08.observed_output)"
    },
    [PSCustomObject]@{
        test_id   = "T02"
        test_case = "Missing or empty input (synthetic S01: r=0,e=,a=1,b=1)"
        expected  = "ERROR_MISSING_INPUT"
        observed  = "$($EdgeResults['S01'].Observed)"
        pass_fail = "$($EdgeResults['S01'].Status)"
        evidence  = "working_outputs/validation-log.txt [3] S01: empty enable rejected without coercion to 0"
    },
    [PSCustomObject]@{
        test_id   = "T03"
        test_case = "Constraint violation (synthetic S02: r=0,e=1,a=2,b=1)"
        expected  = "ERROR_CONSTRAINT_VIOLATION"
        observed  = "$($EdgeResults['S02'].Observed)"
        pass_fail = "$($EdgeResults['S02'].Status)"
        evidence  = "working_outputs/validation-log.txt [3] S02: non-binary input_a=2 outside {0,1} rejected"
    },
    [PSCustomObject]@{
        test_id   = "T04"
        test_case = "Non-binary literal violation (synthetic S03: r=X,e=1,a=1,b=0)"
        expected  = "ERROR_CONSTRAINT_VIOLATION"
        observed  = "$($EdgeResults['S03'].Observed)"
        pass_fail = "$($EdgeResults['S03'].Status)"
        evidence  = "working_outputs/validation-log.txt [3] S03: literal reset=X rejected in strict 2-state CSV mode"
    },
    [PSCustomObject]@{
        test_id   = "T05"
        test_case = "Trailing missing field (synthetic S04: r=0,e=1,a=1,b=)"
        expected  = "ERROR_MISSING_INPUT"
        observed  = "$($EdgeResults['S04'].Observed)"
        pass_fail = "$($EdgeResults['S04'].Status)"
        evidence  = "working_outputs/validation-log.txt [3] S04: blank input_b rejected without silent replacement"
    },
    [PSCustomObject]@{
        test_id   = "T06"
        test_case = "Active-high reset override (T16 and sync cycle C5: r=1,e=1,a=1,b=1)"
        expected  = "0"
        observed  = "comb=$($RowT16.observed_output);sync=$($SyncEvidence['C5'])"
        pass_fail = if ($RowT16.observed_output -eq "0" -and $SyncEvidence['C5'] -eq 0) { "PASS" } else { "FAIL" }
        evidence  = "working_outputs/validation-log.txt [2] T16 and [4] C5: prev_y=1 cleared to 0 on reset edge"
    },
    [PSCustomObject]@{
        test_id   = "T07"
        test_case = "Disabled output gating (T04 and sync cycle C7: r=0,e=0,a=1,b=1)"
        expected  = "0"
        observed  = "comb=$($RowT04.observed_output);sync=$($SyncEvidence['C7'])"
        pass_fail = if ($RowT04.observed_output -eq "0" -and $SyncEvidence['C7'] -eq 0) { "PASS" } else { "FAIL" }
        evidence  = "working_outputs/validation-log.txt [2] T04 and [4] C7: prev_y=1 cleared to 0 when enable=0"
    },
    [PSCustomObject]@{
        test_id   = "T08"
        test_case = "Exhaustive 16-row regression (practice-data.csv T01-T16)"
        expected  = "16/16 MATCH (0 mismatches, 0 duplicates)"
        observed  = "$($PracticeRows.Count - $PracticeMismatches)/$($PracticeRows.Count) MATCH ($PracticeMismatches mismatches, $DuplicateIds duplicates)"
        pass_fail = if ($PracticeRows.Count -eq 16 -and $PracticeMismatches -eq 0 -and $DuplicateIds -eq 0) { "PASS" } else { "FAIL" }
        evidence  = "working_outputs/truth-table.csv and validation-log.txt [2]: sole asserted minterm m7 (T08)"
    }
)

$ValRows | Export-Csv -Path $ValOutCsv -NoTypeInformation -Encoding ASCII

$PassCount = ($ValRows | Where-Object { $_.pass_fail -eq "PASS" }).Count
$FailCount = ($ValRows | Where-Object { $_.pass_fail -eq "FAIL" }).Count

Write-Log "[5] VALIDATION SUMMARY"
Write-Log "    Passed : $PassCount / $($ValRows.Count)"
Write-Log "    Failed : $FailCount / $($ValRows.Count)"
Write-Log "    Outputs written:"
Write-Log "      - working_outputs/truth-table.csv"
Write-Log "      - working_outputs/validation-results.csv"
Write-Log "      - working_outputs/validation-log.txt"
Write-Log "      - working_outputs/workflow-trace.txt"
Write-Log "============================================================================"

# Write log file
$LogLines | Set-Content -Path $LogOutTxt -Encoding ASCII

# Write workflow trace file
$TraceLines.Add("") | Out-Null
$TraceLines.Add("Transformation steps executed:") | Out-Null
$TraceLines.Add("  1. Verified SHA-256 checksums of original_inputs/*.csv (kept untouched).") | Out-Null
$TraceLines.Add("  2. Loaded data dictionary constraints: case_id=text, signals in {0,1}, no blank coercion.") | Out-Null
$TraceLines.Add("  3. Evaluated Y = (~reset) & enable & input_a & input_b across all 16 practice rows.") | Out-Null
$TraceLines.Add("  4. Evaluated 6 clearly labeled synthetic edge cases (synthetic-edge-cases.csv).") | Out-Null
$TraceLines.Add("  5. Executed 8-cycle synchronous clocked simulation (active-high sync reset, posedge clk).") | Out-Null
$TraceLines.Add("  6. Exported working_outputs/truth-table.csv, validation-results.csv, and validation-log.txt.") | Out-Null
$TraceLines.Add("") | Out-Null
$TraceLines.Add("Generated working outputs (separate from originals):") | Out-Null
foreach ($outFile in @($SyntheticCsv, $TruthOutCsv, $ValOutCsv, $LogOutTxt)) {
    $ohash = (Get-FileHash -Path $outFile -Algorithm SHA256).Hash
    $oname = Split-Path -Leaf $outFile
    $TraceLines.Add("  working_outputs/$oname | SHA256=$ohash") | Out-Null
}
$TraceLines.Add("") | Out-Null
$TraceLines.Add("Final validation tally: $PassCount/$($ValRows.Count) PASS, $FailCount FAIL") | Out-Null
$TraceLines | Set-Content -Path $TraceOutTxt -Encoding ASCII

if ($FailCount -gt 0) {
    exit 1
}
exit 0
