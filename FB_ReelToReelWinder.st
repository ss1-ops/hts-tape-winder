(*
  Project: HTS Tape Reel-to-Reel Winding System
  File:    FB_ReelToReelWinder.st
  Purpose: Master (Take-up) / Slave (Pay-off) reel-to-reel winding controller
           with diameter compensation and tension control.
           Designed for very low tension REBCO / 2G HTS tape.
  Version: 1.0
  Date:    2026-04

  NOTICE: Paraphrased/simulated code for portfolio use. Developed under a contractor
          engagement for a client in the HTS magnet / fusion energy sector. Client name
          and proprietary details removed per NDA. Parameters are representative examples
          only; calibrate on the actual machine and material before use.
*)

FUNCTION_BLOCK FB_ReelToReelWinder
VAR_IN_OUT
    AxisMaster   : AXIS_REF;   (* Take-up reel - velocity master *)
    AxisSlave    : AXIS_REF;   (* Pay-off reel - tension slave *)
END_VAR
VAR_INPUT
    bEnable          : BOOL;
    bStart           : BOOL;
    bStop            : BOOL;
    fLineSpeedSet    : LREAL;   (* mm/s - desired web speed *)
    fTensionSet      : LREAL;   (* N  - desired tension *)
    fTensionActual   : LREAL;   (* N  - from load cell, scaled + filtered *)
    stParams         : ST_WinderParams;
    bUseTorqueSlave  : BOOL := FALSE;  (* TRUE = direct torque mode on payoff (recommended) *)
    bReset           : BOOL;
END_VAR
VAR_OUTPUT
    stStatus         : ST_WinderStatus;
    fTorqueSlaveCmd  : LREAL;   (* User must map to drive torque PDO when bUseTorqueSlave = TRUE *)
END_VAR
VAR
    // Motion blocks
    fbPowerM         : MC_Power;
    fbPowerS         : MC_Power;
    fbMoveVelM       : MC_MoveVelocity;
    fbMoveVelS       : MC_MoveVelocity;
    fbHaltM          : MC_Halt;
    fbHaltS          : MC_Halt;
    fbStopM          : MC_Stop;
    fbStopS          : MC_Stop;

    // Diameter calculators
    fbDiaM           : FB_DiameterCalculator;
    fbDiaS           : FB_DiameterCalculator;

    // Tension controller
    fbTensionPID     : FB_TensionPID;

    // Lookup tables (CAM-style)
    fbTorqueTable    : FB_LookupTable1D;
    fbTaperTable     : FB_LookupTable1D;

    // Internal state
    eState           : E_WinderState := eStopped;
    fLengthTotal     : LREAL;
    fVelMasterCmd    : LREAL;
    fVelSlaveFF      : LREAL;
    fVelSlaveTrim    : LREAL;
    fRadiusM         : LREAL;
    fRadiusS         : LREAL;
    fDeltaLength     : LREAL;
    fPrevVelMaster   : LREAL;

    // Monitoring
    tonTensionAlarm  : TON;
    tonTapeBreak     : TON;
    fTensionPrev     : LREAL;

    // Constants / tuning
    fTaskCycleTime   : LREAL := 0.001;  (* Adjust to your motion task period *)
END_VAR

// ============================================================
// 1. AXIS POWER (call every cycle)
// ============================================================
fbPowerM(
    Axis         := AxisMaster,
    bRegulatorOn := bEnable AND (eState <> eError),
    bDriveStart  := bEnable AND (eState <> eError)
);

fbPowerS(
    Axis         := AxisSlave,
    bRegulatorOn := bEnable AND (eState <> eError),
    bDriveStart  := bEnable AND (eState <> eError)
);

// ============================================================
// 2. LENGTH & DIAMETER ESTIMATION
//    Best practice: derive delta length from a precision web encoder.
//    Fallback: integrate master axis velocity (less accurate due to slip/creep).
// ============================================================
VAR
    fVelM_Act : LREAL := AxisMaster.NcToPlc.Velocity;  // Adapt field name to your axis type
END_VAR

// Convert axis velocity units → mm/s web speed (YOU MUST TUNE fAxisVelScale)
fDeltaLength := (fVelM_Act * stParams.fAxisVelScale) * fTaskCycleTime * 1000.0;  // rough conversion
fLengthTotal := fLengthTotal + fDeltaLength;

// Update both reels (pay-off unwinds → negative delta)
fbDiaM(
    bEnable        := bEnable,
    fLengthDelta   := fDeltaLength,
    fCoreDia       := stParams.fCoreDiaTakeUp,
    fTapeThickness := stParams.fTapeThickness,
    fInitialDia    := stParams.fInitialDiaTakeUp,
    bReset         := bReset
);

fbDiaS(
    bEnable        := bEnable,
    fLengthDelta   := -fDeltaLength,
    fCoreDia       := stParams.fCoreDiaPayOff,
    fTapeThickness := stParams.fTapeThickness,
    fInitialDia    := stParams.fInitialDiaPayOff,
    bReset         := bReset
);

fRadiusM := fbDiaM.fCurrentRadius;
fRadiusS := fbDiaS.fCurrentRadius;

// ============================================================
// 2b. LOOKUP TABLE EVALUATION (torque correction + taper)
// ============================================================
fbTorqueTable(
    stTable   := stParams.stTables.stTorqueCorrection,
    fInput    := fRadiusS * 2.0,   (* Use payoff diameter as X *)
    bReset    := bReset
);

fbTaperTable(
    stTable   := stParams.stTables.stTaperTension,
    fInput    := fbDiaM.fCurrentDia,   (* Use take-up diameter as X *)
    bReset    := bReset
);

// ============================================================
// 3. TENSION PID (always active when enabled)
// ============================================================
fbTensionPID(
    bEnable   := bEnable,
    fSetpoint := fTensionSet,
    fActual   := fTensionActual,
    fKp       := stParams.fKpTension,
    fKi       := stParams.fKiTension,
    fKd       := stParams.fKdTension,
    fOutMax   := stParams.fTensionTrimMax,
    fOutMin   := -stParams.fTensionTrimMax,
    bReset    := bReset,
    fDt       := fTaskCycleTime
);
fVelSlaveTrim := fbTensionPID.fOutput;

// ============================================================
// 4. STATE MACHINE
// ============================================================
CASE eState OF

    eStopped:
        IF bStart AND bEnable AND fbPowerM.Status AND fbPowerS.Status THEN
            eState := eStarting;
            // Optional: insert "establish tension" phase here before ramping speed
        END_IF

    eStarting:
        // Add any pre-tensioning or synchronization logic here if required
        eState := eRunning;

    eRunning:
        IF bStop THEN
            eState := eStopping;
        END_IF

        // ------------------------------------------------------------
        // MASTER VELOCITY COMMAND (line speed reference)
        // ------------------------------------------------------------
        fVelMasterCmd := LIMIT(0.0, fLineSpeedSet, stParams.fLineSpeedMax);

        // ------------------------------------------------------------
        // SLAVE FEEDFORWARD (surface speed matching)
        // ------------------------------------------------------------
        IF fRadiusS > 1.0 AND fRadiusM > 1.0 THEN
            // Positive direction assumption: both reels rotate such that web moves from slave → master
            fVelSlaveFF := fVelMasterCmd * (fRadiusS / fRadiusM);
        ELSE
            fVelSlaveFF := fVelMasterCmd;
        END_IF

        // ------------------------------------------------------------
        // EFFECTIVE TENSION SETPOINT (taper via table or simple linear)
        // ------------------------------------------------------------
        VAR
            fEffectiveTension : LREAL := fTensionSet;
        END_VAR

        IF stParams.stTables.bUseTaperTable AND fbTaperTable.bValid THEN
            // Preferred: full lookup table (most flexible)
            fEffectiveTension := fbTaperTable.fOutput;
        ELSIF stParams.bEnableTaperTension AND stParams.fTaperTensionFactor > 0.0 THEN
            // Fallback: simple linear taper
            VAR
                fBuildRatio : LREAL := (fbDiaM.fCurrentDia - stParams.fCoreDiaTakeUp) /
                                       (stParams.fInitialDiaTakeUp - stParams.fCoreDiaTakeUp);
            END_VAR
            fBuildRatio := LIMIT(0.0, fBuildRatio, 1.0);
            fEffectiveTension := fTensionSet * (1.0 - stParams.fTaperTensionFactor * fBuildRatio);
        END_IF

        // ------------------------------------------------------------
        // COMMAND AXES
        // ------------------------------------------------------------
        IF NOT bUseTorqueSlave THEN
            // VELOCITY MODE on both axes
            fbMoveVelM(
                Axis          := AxisMaster,
                Execute       := TRUE,
                Velocity      := fVelMasterCmd / stParams.fAxisVelScale,
                Acceleration  := stParams.fAccel,
                Deceleration  := stParams.fDecel,
                Jerk          := stParams.fJerk
            );

            fbMoveVelS(
                Axis          := AxisSlave,
                Execute       := TRUE,
                Velocity      := (fVelSlaveFF + fVelSlaveTrim) / stParams.fAxisVelScale,
                Acceleration  := stParams.fAccel,
                Deceleration  := stParams.fDecel,
                Jerk          := stParams.fJerk
            );
            fTorqueSlaveCmd := 0.0;

        ELSE
            // VELOCITY on master + TORQUE on slave (RECOMMENDED for REBCO payoff)
            fbMoveVelM(
                Axis          := AxisMaster,
                Execute       := TRUE,
                Velocity      := fVelMasterCmd / stParams.fAxisVelScale,
                Acceleration  := stParams.fAccel,
                Deceleration  := stParams.fDecel,
                Jerk          := stParams.fJerk
            );

            // ------------------------------------------------------------
            // TORQUE MODE (recommended for precision REBCO payoff)
            // ------------------------------------------------------------
            // Base feedforward = EffectiveTension × Radius (machine-specific scaling required)
            VAR
                fTorqueFF : LREAL := fEffectiveTension * fRadiusS * 0.001;   // <<< TUNE THIS SCALING FACTOR
            END_VAR

            // Add empirical correction from lookup table (the real power of CAM tables)
            IF stParams.stTables.bUseTorqueTable AND fbTorqueTable.bValid THEN
                fTorqueFF := fTorqueFF + fbTorqueTable.fOutput;
            END_IF

            fTorqueSlaveCmd := fTorqueFF + (fVelSlaveTrim * 0.02);   // PID trim contribution - tune coefficient

            // NOTE: You must configure the slave drive for torque mode (CoE object or startup list)
            // and map the torque setpoint to a variable that this FB writes.
        END_IF

        // ------------------------------------------------------------
        // TENSION MONITORING & ALARMS
        // ------------------------------------------------------------
        VAR
            fTensionErr : LREAL := fTensionActual - fTensionSet;
        END_VAR

        tonTensionAlarm(
            IN := ABS(fTensionErr) > stParams.fTensionAlarmTol,
            PT := T#1500MS
        );

        // Simple tape-break detection (rapid drop while running)
        IF fTensionPrev > 0.5 AND fTensionActual < 0.3 * fTensionPrev THEN
            tonTapeBreak(IN := TRUE, PT := T#300MS);
        ELSE
            tonTapeBreak(IN := FALSE);
        END_IF
        fTensionPrev := fTensionActual;

        IF tonTapeBreak.Q THEN
            eState := eStopping;   // or go directly to error
            stStatus.bTapeBreakDetected := TRUE;
        END_IF

    eStopping:
        fbStopM(Axis := AxisMaster, Execute := TRUE, Deceleration := stParams.fDecel);
        fbStopS(Axis := AxisSlave,  Execute := TRUE, Deceleration := stParams.fDecel);

        IF fbStopM.Done AND fbStopS.Done THEN
            eState := eStopped;
        END_IF

    eError:
        // Hold everything stopped. Require bReset to clear.
        fbStopM(Axis := AxisMaster, Execute := TRUE, Deceleration := stParams.fDecel * 2.0);
        fbStopS(Axis := AxisSlave,  Execute := TRUE, Deceleration := stParams.fDecel * 2.0);
END_CASE

// ============================================================
// 5. STATUS OUTPUT
// ============================================================
stStatus.eState            := eState;
stStatus.fLineSpeedSet     := fVelMasterCmd;
stStatus.fLineSpeedActual  := fVelM_Act * stParams.fAxisVelScale;  // adapt units
stStatus.fTensionSet       := fTensionSet;
stStatus.fTensionActual    := fTensionActual;
stStatus.fDiaTakeUp        := fbDiaM.fCurrentDia;
stStatus.fDiaPayOff        := fbDiaS.fCurrentDia;
stStatus.fLengthTotal      := fLengthTotal;
stStatus.fTensionError     := fbTensionPID.fError;
stStatus.bTensionInSpec    := ABS(fbTensionPID.fError) <= stParams.fTensionAlarmTol;
stStatus.bError            := (eState = eError);
stStatus.nErrorID          := 0;  // Extend with real error codes

// Simple safety interlock example (expand heavily)
IF (fTensionActual > stParams.fTensionMax) OR (fTensionActual < stParams.fTensionMin) THEN
    IF eState = eRunning THEN
        eState := eStopping;
    END_IF
END_IF
END_FUNCTION_BLOCK
