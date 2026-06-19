(*
  Project: HTS Tape Reel-to-Reel Winding System
  File:    FB_LookupTable1D.st
  Purpose: High-quality 1D lookup table with linear interpolation.
           Designed for torque feedforward correction and taper tension profiles
           in precision winding applications.
  Features:
    - Strictly increasing X validation
    - Linear interpolation between points
    - Configurable end behavior (clamp vs extrapolate)
    - Validity flag and diagnostic outputs
    - Safe handling of degenerate tables
  Version: 1.0
  Date:    2026-04

  NOTICE: Paraphrased/simulated code for portfolio use. Developed under a contractor
          engagement for a client in the HTS magnet / fusion energy sector. Client name
          and proprietary details removed per NDA. Parameters are representative examples
          only; calibrate on the actual machine and material before use.
*)

FUNCTION_BLOCK FB_LookupTable1D
VAR_IN_OUT
    stTable      : ST_LookupTable1D;   (* Table definition (X/Y arrays + config) *)
END_VAR
VAR_INPUT
    fInput       : LREAL;              (* Independent variable (e.g. diameter, length, speed) *)
    bReset       : BOOL;
    bValidate    : BOOL := TRUE;       (* Perform validation on rising edge of bEnable *)
END_VAR
VAR_OUTPUT
    fOutput      : LREAL;              (* Interpolated / extrapolated result *)
    bValid       : BOOL;               (* TRUE when table is usable *)
    nErrorCode   : UDINT;              (* 0 = OK, >0 = problem *)
    sError       : STRING(80);
END_VAR
VAR
    bLastValidate : BOOL;
    bTableOK      : BOOL;
END_VAR

// ============================================================
// RESET
// ============================================================
IF bReset THEN
    fOutput     := 0.0;
    bValid      := FALSE;
    nErrorCode  := 0;
    sError      := '';
    bTableOK    := FALSE;
    RETURN;
END_IF

// ============================================================
// TABLE VALIDATION (run when requested or on first use)
// ============================================================
IF (bValidate AND NOT bLastValidate) OR NOT bTableOK THEN
    FB_LookupTable1D_Validate(
        stTable    := stTable,
        bValid     => bTableOK,
        nErrorCode => nErrorCode,
        sError     => sError
    );
END_IF
bLastValidate := bValidate;

bValid := bTableOK;

// ============================================================
// LOOKUP / INTERPOLATION
// ============================================================
IF NOT bTableOK OR NOT stTable.bEnable THEN
    fOutput := 0.0;   // Safe default - no correction
    RETURN;
END_IF

// Find the segment and interpolate
VAR
    i          : UINT;
    nPoints    : UINT := stTable.nNumPoints;
    fX0, fX1   : LREAL;
    fY0, fY1   : LREAL;
    fFraction  : LREAL;
END_VAR

// Handle below first point
IF fInput <= stTable.fX[0] THEN
    IF stTable.bClampOutput THEN
        fOutput := stTable.fY[0];
    ELSE
        // Extrapolate using first segment slope
        IF nPoints >= 2 AND (stTable.fX[1] <> stTable.fX[0]) THEN
            fFraction := (fInput - stTable.fX[0]) / (stTable.fX[1] - stTable.fX[0]);
            fOutput := stTable.fY[0] + fFraction * (stTable.fY[1] - stTable.fY[0]);
        ELSE
            fOutput := stTable.fY[0];
        END_IF
    END_IF
    RETURN;
END_IF

// Handle above last point
IF fInput >= stTable.fX[nPoints-1] THEN
    IF stTable.bClampOutput THEN
        fOutput := stTable.fY[nPoints-1];
    ELSE
        // Extrapolate using last segment
        IF nPoints >= 2 AND (stTable.fX[nPoints-1] <> stTable.fX[nPoints-2]) THEN
            fFraction := (fInput - stTable.fX[nPoints-2]) / (stTable.fX[nPoints-1] - stTable.fX[nPoints-2]);
            fOutput := stTable.fY[nPoints-2] + fFraction * (stTable.fY[nPoints-1] - stTable.fY[nPoints-2]);
        ELSE
            fOutput := stTable.fY[nPoints-1];
        END_IF
    END_IF
    RETURN;
END_IF

// Binary search for the correct segment (simple linear scan is fine for <=32 points)
FOR i := 0 TO nPoints-2 DO
    IF (fInput >= stTable.fX[i]) AND (fInput < stTable.fX[i+1]) THEN
        fX0 := stTable.fX[i];
        fX1 := stTable.fX[i+1];
        fY0 := stTable.fY[i];
        fY1 := stTable.fY[i+1];

        IF (fX1 - fX0) <> 0.0 THEN
            fFraction := (fInput - fX0) / (fX1 - fX0);
            fOutput := fY0 + fFraction * (fY1 - fY0);
        ELSE
            fOutput := fY0;   // Degenerate point
        END_IF

        EXIT;
    END_IF
END_FOR
END_FUNCTION_BLOCK

// ============================================================
// Internal validation function (not exposed as public FB)
// ============================================================
FUNCTION FB_LookupTable1D_Validate
VAR_IN_OUT
    stTable    : ST_LookupTable1D;
END_VAR
VAR_OUTPUT
    bValid     : BOOL;
    nErrorCode : UDINT;
    sError     : STRING(80);
END_VAR
VAR
    i          : UINT;
    nPoints    : UINT := stTable.nNumPoints;
END_VAR

bValid     := FALSE;
nErrorCode := 0;
sError     := '';

IF nPoints < 2 THEN
    nErrorCode := 1;
    sError := 'Need at least 2 points';
    RETURN;
END_IF

IF nPoints > 32 THEN
    nErrorCode := 2;
    sError := 'Too many points (max 32)';
    RETURN;
END_IF

// Check strictly increasing X values
FOR i := 1 TO nPoints-1 DO
    IF stTable.fX[i] <= stTable.fX[i-1] THEN
        nErrorCode := 10 + i;
        sError := 'X values must be strictly increasing';
        RETURN;
    END_IF
END_FOR

bValid := TRUE;
END_FUNCTION
