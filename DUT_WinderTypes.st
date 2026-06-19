(*
  Project: HTS Tape Reel-to-Reel Winding System
  File:    DUT_WinderTypes.st
  Purpose: Data types (DUTs) for reel-to-reel master/slave winding controller
  Version: 1.0
  Date:    2026-04

  NOTICE: Paraphrased/simulated code for portfolio use. Developed under a contractor
          engagement for a client in the HTS magnet / fusion energy sector. Client name
          and proprietary details removed per NDA. Parameters are representative examples
          only; calibrate on the actual machine and material before use.
*)

TYPE E_WinderState :
(
    eStopped  := 0,
    eStarting := 1,
    eRunning  := 2,
    eStopping := 3,
    eError    := 4
);
END_TYPE

TYPE ST_WinderParams :
    // ============================================================
    // PROCESS LIMITS (REBCO / HTS tape - START CONSERVATIVE)
    // ============================================================
    fLineSpeedMax         : LREAL := 30.0;     (* mm/s - maximum line speed *)
    fLineSpeedDefault     : LREAL := 10.0;     (* mm/s *)

    fTensionSetDefault    : LREAL := 2.5;      (* N - typical starting value for many REBCO processes *)
    fTensionMax           : LREAL := 8.0;      (* N - hard safety limit *)
    fTensionMin           : LREAL := 0.3;      (* N - hard safety limit *)
    fTensionAlarmTol      : LREAL := 0.4;      (* N - deviation before alarm / reduced speed *)

    // ============================================================
    // TAPE & REEL GEOMETRY (MUST BE CALIBRATED)
    // ============================================================
    fTapeThickness        : LREAL := 0.08;     (* mm - EFFECTIVE thickness including any interleave *)
    fCoreDiaTakeUp        : LREAL := 60.0;     (* mm - bare core diameter *)
    fCoreDiaPayOff        : LREAL := 60.0;     (* mm *)
    fInitialDiaTakeUp     : LREAL := 90.0;     (* mm - starting OD on take-up *)
    fInitialDiaPayOff     : LREAL := 140.0;    (* mm - starting OD on pay-off *)

    // ============================================================
    // MECHANICAL SCALING (CRITICAL - MEASURE ON YOUR MACHINE)
    // ============================================================
    fMotorRevsPerReelRev  : LREAL := 1.0;      (* pulley or gear ratio: motor revs per reel revolution *)
    fAxisVelScale         : LREAL := 1.0;      (* axis velocity units per motor rev/s - depends on NC scaling *)

    // ============================================================
    // MOTION RAMPS (VERY GENTLE FOR REBCO)
    // ============================================================
    fAccel                : LREAL := 50.0;     (* mm/s² *)
    fDecel                : LREAL := 80.0;     (* mm/s² *)
    fJerk                 : LREAL := 200.0;    (* mm/s³ - if using jerk-limited profiles *)

    // ============================================================
    // TENSION PID (START VERY CONSERVATIVE)
    // ============================================================
    fKpTension            : LREAL := 0.6;
    fKiTension            : LREAL := 0.08;
    fKdTension            : LREAL := 0.0;
    fTensionTrimMax       : LREAL := 12.0;     (* mm/s velocity trim OR Nm equivalent in torque mode *)

    // ============================================================
    // OPTIONAL FEATURES
    // ============================================================
    bEnableTaperTension   : BOOL  := FALSE;    (* Reduce tension as take-up diameter grows (simple linear) *)
    fTaperTensionFactor   : LREAL := 0.0;      (* 0.0 = no taper, 0.3 = 30% reduction at full build *)

    // ============================================================
    // LOOKUP TABLE CONFIGURATION (CAM-style tables)
    // ============================================================
    stTables              : ST_WinderTables;   (* Contains torque correction + taper tables *)
END_TYPE

TYPE ST_WinderStatus :
    eState                : E_WinderState;
    fLineSpeedSet         : LREAL;   (* mm/s - commanded *)
    fLineSpeedActual      : LREAL;   (* mm/s - from master feedback *)
    fTensionSet           : LREAL;   (* N *)
    fTensionActual        : LREAL;   (* N - from load cell, filtered & scaled *)
    fDiaTakeUp            : LREAL;   (* mm *)
    fDiaPayOff            : LREAL;   (* mm *)
    fLengthTotal          : LREAL;   (* mm - total tape wound this reel *)
    fTensionError         : LREAL;   (* N - setpoint - actual *)
    bTensionInSpec        : BOOL;
    bTapeBreakDetected    : BOOL;
    bError                : BOOL;
    nErrorID              : UDINT;
    sErrorMessage         : STRING(255);
END_TYPE

TYPE ST_WinderCommands :
    bEnable               : BOOL;
    bStart                : BOOL;
    bStop                 : BOOL;
    bReset                : BOOL;
    bJogMasterFwd         : BOOL;
    bJogMasterRev         : BOOL;
    bJogSlaveFwd          : BOOL;
    bJogSlaveRev          : BOOL;
    bEstablishTension     : BOOL;    (* Pre-load phase before full run *)
END_TYPE

(*
  Lookup table definition for 1D interpolation.
  Used for torque feedforward correction and non-linear taper tension.
  Max 32 points is more than enough for winding applications.
*)
TYPE ST_LookupTable1D :
STRUCT
    bEnable          : BOOL;                    (* Enable this table *)
    bClampOutput     : BOOL := TRUE;            (* TRUE = clamp at table ends, FALSE = linear extrapolate *)
    nNumPoints       : UINT := 0;               (* Number of valid points currently loaded (2..32) *)
    fX               : ARRAY[0..31] OF LREAL;   (* Independent variable (diameter, length, speed, etc.) *)
    fY               : ARRAY[0..31] OF LREAL;   (* Dependent variable (torque offset, tension multiplier, etc.) *)
END_STRUCT
END_TYPE

(*
  Container for all lookup tables used by the winder.
  These are passed through ST_WinderParams for easy recipe handling.
*)
TYPE ST_WinderTables :
STRUCT
    // Torque feedforward correction on payoff (most valuable table)
    // X = Payoff diameter (mm), Y = Additional torque offset (Nm or drive units)
    stTorqueCorrection : ST_LookupTable1D;

    // Non-linear taper tension profile
    // X = Take-up diameter (mm) or wound length (mm), Y = Tension setpoint (N) or multiplier
    stTaperTension     : ST_LookupTable1D;

    bUseTorqueTable    : BOOL := FALSE;
    bUseTaperTable     : BOOL := FALSE;
END_STRUCT
END_TYPE
