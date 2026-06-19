(*
  Project: HTS Tape Reel-to-Reel Winding System
  File:    00_Winder_DefaultParams.st
  Purpose: Ready-to-use default parameter structure for quick loading in recipes or at startup.
           Copy the values you like into your recipe system or GVL.
  Version: 1.0
  Date:    2026-04

  NOTICE: Paraphrased/simulated code for portfolio use. Developed under a contractor
          engagement for a client in the HTS magnet / fusion energy sector. Client name
          and proprietary details removed per NDA. Parameters are representative examples
          only; calibrate on the actual machine and material before use.
*)

VAR_GLOBAL CONSTANT
    WinderParams_Default : ST_WinderParams := (
        fLineSpeedMax         := 25.0,
        fLineSpeedDefault     := 8.0,
        fTensionSetDefault    := 2.2,
        fTensionMax           := 7.0,
        fTensionMin           := 0.35,
        fTensionAlarmTol      := 0.35,
        fTapeThickness        := 0.085,
        fCoreDiaTakeUp        := 55.0,
        fCoreDiaPayOff        := 55.0,
        fInitialDiaTakeUp     := 82.0,
        fInitialDiaPayOff     := 132.0,
        fMotorRevsPerReelRev  := 1.0,
        fAxisVelScale         := 1.0,        (* <<< MEASURE THIS ON YOUR MACHINE *)
        fAccel                := 35.0,
        fDecel                := 55.0,
        fJerk                 := 180.0,
        fKpTension            := 0.55,
        fKiTension            := 0.065,
        fKdTension            := 0.0,
        fTensionTrimMax       := 10.0,
        bEnableTaperTension   := FALSE,
        fTaperTensionFactor   := 0.25
    );
END_VAR
