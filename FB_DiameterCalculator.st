(*
  Project: HTS Tape Reel-to-Reel Winding System
  File:    FB_DiameterCalculator.st
  Purpose: Bidirectional reel diameter estimator using wound length integration.
           Works for both take-up (winding) and pay-off (unwinding).
  Formula: L = (π / (4·t)) · (D² - Dcore²)
           D = √(Dcore² + 4·t·L / π)
  Version: 1.0
  Date:    2026-04

  NOTICE: Paraphrased/simulated code for portfolio use. Developed under a contractor
          engagement for a client in the HTS magnet / fusion energy sector. Client name
          and proprietary details removed per NDA. Parameters are representative examples
          only; calibrate on the actual machine and material before use.
*)

FUNCTION_BLOCK FB_DiameterCalculator
VAR_INPUT
    bEnable          : BOOL;    (* Enable diameter tracking *)
    fLengthDelta     : LREAL;   (* Incremental length this cycle: + for wind, - for unwind [mm] *)
    fCoreDia         : LREAL;   (* Bare core diameter [mm] *)
    fTapeThickness   : LREAL;   (* Effective tape thickness including interleave [mm] *)
    fInitialDia      : LREAL;   (* Starting outer diameter at the beginning of this reel [mm] *)
    bReset           : BOOL;    (* Reset and re-initialize from fInitialDia *)
END_VAR
VAR_OUTPUT
    fCurrentDia      : LREAL;   (* Current outer diameter [mm] *)
    fCurrentRadius   : LREAL;   (* Current radius [mm] *)
    fWoundLength     : LREAL;   (* Accumulated wound length from core [mm] *)
END_VAR
VAR
    fWoundLenInternal : LREAL;
    bInitialized      : BOOL;
END_VAR

// ============================================================
// INITIALIZATION / RESET
// ============================================================
IF bReset OR NOT bInitialized THEN
    // Calculate initial wound length from known starting diameter
    IF fTapeThickness > 0.001 AND fInitialDia > fCoreDia THEN
        fWoundLenInternal := (CONST.PI / (4.0 * fTapeThickness)) * 
                             (fInitialDia * fInitialDia - fCoreDia * fCoreDia);
    ELSE
        fWoundLenInternal := 0.0;
    END_IF
    bInitialized := TRUE;
END_IF

// ============================================================
// DIAMETER UPDATE
// ============================================================
IF bEnable AND bInitialized THEN
    fWoundLenInternal := fWoundLenInternal + fLengthDelta;

    // Clamp to non-negative
    IF fWoundLenInternal < 0.0 THEN
        fWoundLenInternal := 0.0;
    END_IF

    // Calculate current diameter from wound length
    IF fTapeThickness > 0.001 THEN
        fCurrentDia := SQRT(fCoreDia * fCoreDia + 
                           (4.0 * fTapeThickness * fWoundLenInternal / CONST.PI));
    ELSE
        fCurrentDia := fCoreDia;  // Fallback - invalid thickness
    END_IF

    fCurrentRadius := fCurrentDia * 0.5;
    fWoundLength   := fWoundLenInternal;
ELSE
    // Hold last value when disabled
END_IF
END_FUNCTION_BLOCK
