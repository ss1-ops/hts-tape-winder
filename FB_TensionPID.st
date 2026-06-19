(*
  Project: HTS Tape Reel-to-Reel Winding System
  File:    FB_TensionPID.st
  Purpose: Industrial PID controller for web tension.
           - Derivative on process variable (less noise)
           - Anti-windup with conditional integration
           - Output clamping with back-calculation
  Version: 1.0
  Date:    2026-04

  NOTICE: Paraphrased/simulated code for portfolio use. Developed under a contractor
          engagement for a client in the HTS magnet / fusion energy sector. Client name
          and proprietary details removed per NDA. Parameters are representative examples
          only; calibrate on the actual machine and material before use.
*)

FUNCTION_BLOCK FB_TensionPID
VAR_INPUT
    bEnable       : BOOL;
    fSetpoint     : LREAL;   (* Desired tension [N] *)
    fActual       : LREAL;   (* Measured tension from load cell, filtered & scaled [N] *)
    fKp           : LREAL;
    fKi           : LREAL;
    fKd           : LREAL;
    fOutMax       : LREAL;   (* Maximum allowed output (velocity trim mm/s or torque trim) *)
    fOutMin       : LREAL := -10000.0;
    bReset        : BOOL;
    fDt           : LREAL := 0.001;   (* Sample time in seconds - pass from task if not 1 ms *)
END_VAR
VAR_OUTPUT
    fOutput       : LREAL;   (* Controller output (trim value) *)
    fError        : LREAL;
END_VAR
VAR
    fIntegral     : LREAL;
    fPrevActual   : LREAL;
    fPrevError    : LREAL;
    bFirstCycle   : BOOL := TRUE;
END_VAR

// ============================================================
// RESET
// ============================================================
IF bReset THEN
    fIntegral   := 0.0;
    fPrevActual := fActual;
    fPrevError  := 0.0;
    bFirstCycle := TRUE;
    fOutput     := 0.0;
    fError      := 0.0;
    RETURN;
END_IF

IF NOT bEnable THEN
    fOutput     := 0.0;
    fIntegral   := 0.0;   // Optional: comment out if you want bumpless re-enable
    fError      := 0.0;
    bFirstCycle := TRUE;
    RETURN;
END_IF

// ============================================================
// PID CALCULATION
// ============================================================
fError := fSetpoint - fActual;

// Proportional
VAR
    fP : LREAL := fKp * fError;
END_VAR

// Integral (with simple anti-windup preparation)
fIntegral := fIntegral + fKi * fError * fDt;

// Derivative on Process Variable (recommended for tension)
VAR
    fD : LREAL := 0.0;
END_VAR
IF NOT bFirstCycle THEN
    fD := fKd * (fPrevActual - fActual) / fDt;
END_IF
fPrevActual := fActual;
bFirstCycle := FALSE;

// Sum
VAR
    fUnclamped : LREAL := fP + fIntegral + fD;
END_VAR

// ============================================================
// OUTPUT CLAMPING + ANTI-WINDUP
// ============================================================
fOutput := LIMIT(fOutMin, fUnclamped, fOutMax);

// Anti-windup: back off integral if we are saturated in the wrong direction
IF (fOutput >= fOutMax AND fError > 0.0) OR (fOutput <= fOutMin AND fError < 0.0) THEN
    fIntegral := fIntegral - fKi * fError * fDt;
END_IF

// Store for next cycle
fPrevError := fError;
END_FUNCTION_BLOCK
