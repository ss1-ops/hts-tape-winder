(*
  Project: HTS Tape Reel-to-Reel Winding System
  File:    MAIN_Winder_Example.st
  Purpose: Example program showing instantiation, parameter handling,
           safety layer, and basic HMI interfacing for the reel-to-reel winder.
  Version: 1.0
  Date:    2026-04

  NOTICE: Paraphrased/simulated code for portfolio use. Developed under a contractor
          engagement for a client in the HTS magnet / fusion energy sector. Client name
          and proprietary details removed per NDA. Parameters are representative examples
          only; calibrate on the actual machine and material before use.
*)

PROGRAM MAIN_Winder
VAR
    // ============================================================
    // WINDER INSTANCE
    // ============================================================
    fbWinder         : FB_ReelToReelWinder;

    // ============================================================
    // AXIS REFERENCES (link in TwinCAT → Motion → Axes)
    // ============================================================
    AxisTakeUp       AT %Q* : AXIS_REF;   // Master - Take-up
    AxisPayOff       AT %Q* : AXIS_REF;   // Slave  - Pay-off

    // ============================================================
    // PROCESS SETPOINTS (from HMI / recipe / manual)
    // ============================================================
    g_fLineSpeedSet  : LREAL := 8.0;      (* mm/s *)
    g_fTensionSet    : LREAL := 2.2;      (* N - start low! *)

    // ============================================================
    // LOAD CELL INPUT (scaled & filtered to Newtons)
    // ============================================================
    // Best: EL3356 / ELM35xx with proper calibration in terminal or PLC
    g_fTensionActual : LREAL;             (* Must be updated every cycle from I/O *)

    // ============================================================
    // COMMANDS (from HMI buttons, sequencer, etc.)
    // ============================================================
    g_bEnable        : BOOL := TRUE;
    g_bStart         : BOOL;
    g_bStop          : BOOL;
    g_bReset         : BOOL;
    g_bUseTorqueMode : BOOL := TRUE;      (* Highly recommended for payoff *)

    // ============================================================
    // STATUS & DIAGNOSTICS
    // ============================================================
    stWinderStatus   : ST_WinderStatus;
    stWinderParams   : ST_WinderParams;

    // ============================================================
    // SAFETY / INTERLOCKS (local or from higher-level safety PLC)
    // ============================================================
    bEStop           : BOOL;
    bGuardClosed     : BOOL := TRUE;
    bTapePresent     : BOOL := TRUE;
    bServoFault      : BOOL;
END_VAR

// ============================================================
// LOAD DEFAULT PARAMETERS ON FIRST CYCLE (or on recipe load)
// ============================================================
IF NOT bParamsLoaded THEN
    stWinderParams := ST_WinderParams(   // Uses the defaults defined in the DUT
        fLineSpeedMax      := 25.0,
        fTensionSetDefault := 2.2,
        fTapeThickness     := 0.085,     // Calibrate for your specific tape + interleave
        fCoreDiaTakeUp     := 55.0,
        fCoreDiaPayOff     := 55.0,
        fInitialDiaTakeUp  := 82.0,
        fInitialDiaPayOff  := 135.0,
        fAxisVelScale      := 1.0,       // <<< CRITICAL - measure on your machine
        fAccel             := 35.0,
        fDecel             := 60.0,
        fKpTension         := 0.55,
        fKiTension         := 0.06,
        fTensionTrimMax    := 10.0
    );

    // ============================================================
    // OPTIONAL: POPULATE LOOKUP TABLES (example data - replace with real measurements)
    // ============================================================
    // Torque correction table: X = payoff diameter (mm), Y = extra torque (drive units)
    WITH stWinderParams.stTables.stTorqueCorrection DO
        bEnable      := TRUE;
        bClampOutput := TRUE;
        nNumPoints   := 6;
        fX[0] := 60.0;   fY[0] :=  0.012;
        fX[1] := 80.0;   fY[1] :=  0.008;
        fX[2] := 100.0;  fY[2] :=  0.003;
        fX[3] := 120.0;  fY[3] := -0.002;
        fX[4] := 140.0;  fY[4] := -0.005;
        fX[5] := 160.0;  fY[5] := -0.007;
    END_WITH
    stWinderParams.stTables.bUseTorqueTable := TRUE;

    // Taper tension table: X = take-up diameter (mm), Y = desired tension (N)
    WITH stWinderParams.stTables.stTaperTension DO
        bEnable      := TRUE;
        bClampOutput := TRUE;
        nNumPoints   := 5;
        fX[0] := 82.0;   fY[0] := 2.40;
        fX[1] := 110.0;  fY[1] := 2.15;
        fX[2] := 140.0;  fY[2] := 1.95;
        fX[3] := 170.0;  fY[3] := 1.80;
        fX[4] := 200.0;  fY[4] := 1.70;
    END_WITH
    stWinderParams.stTables.bUseTaperTable := TRUE;

    bParamsLoaded := TRUE;
END_IF

// ============================================================
// CALL THE WINDER FB (must be in a high-priority real-time task)
// ============================================================
fbWinder(
    AxisMaster     := AxisTakeUp,
    AxisSlave      := AxisPayOff,
    bEnable        := g_bEnable AND NOT bEStop,
    bStart         := g_bStart AND bGuardClosed AND bTapePresent,
    bStop          := g_bStop OR bEStop OR NOT bGuardClosed,
    fLineSpeedSet  := g_fLineSpeedSet,
    fTensionSet    := g_fTensionSet,
    fTensionActual := g_fTensionActual,
    stParams       := stWinderParams,
    bUseTorqueSlave:= g_bUseTorqueMode,
    bReset         := g_bReset,
    stStatus       => stWinderStatus,
    fTorqueSlaveCmd=> g_fTorquePayoffCmd   // Map this to drive if using torque mode
);

// ============================================================
// HARD SAFETY LAYER (outside the FB - never bypass)
// ============================================================
IF (stWinderStatus.fTensionActual > stWinderParams.fTensionMax) OR
   (stWinderStatus.fTensionActual < stWinderParams.fTensionMin) OR
    bEStop OR
    NOT bGuardClosed OR
    stWinderStatus.bTapeBreakDetected THEN

    g_bStop := TRUE;
    // Consider additional actions: open brakes, STO, log event, etc.
END_IF

// ============================================================
// SIMPLE ERROR HANDLING
// ============================================================
IF stWinderStatus.bError THEN
    // Log, alarm, notify higher system
END_IF

// ============================================================
// OPTIONAL: WRITE TORQUE COMMAND TO SLAVE DRIVE
// ============================================================
// If bUseTorqueMode = TRUE, you must map g_fTorquePayoffCmd to the
// correct CoE object (usually 0x6071 or manufacturer-specific torque setpoint)
// via a mapped variable or TcCOM.

VAR
    g_fTorquePayoffCmd : LREAL;
    bParamsLoaded      : BOOL;
END_VAR
END_PROGRAM
