# REBCO Tape Reel-to-Reel Winding System
## Beckhoff TwinCAT 3 – Master/Slave Servo Tension Control

> **Sanitization & Portfolio Notice**
> This repository contains paraphrased/simulated artifacts developed under a contractor engagement
> for a client in the high-temperature superconducting magnet / fusion energy sector. All client
> names, specific locations, proprietary process parameters, geometries, and trade-secret
> information have been removed or generalized per the terms of the engagement NDA. Code and
> designs are presented for portfolio, educational, and technical demonstration purposes only.
> No client confidential information is disclosed. Parameter values and table contents are
> representative examples only and must be calibrated on the actual machine and material.

**Application:** Precision winding of REBCO (2G HTS) tape under tight tension control  
**Version:** 1.0  
**Date:** 2026-04

---

## Overview

This package provides production-ready Structured Text (ST) code for a high-precision reel-to-reel winding table using two Beckhoff servo axes:

- **Master (Take-up)**: Velocity-controlled for precise line speed.
- **Slave (Pay-off)**: Tension-controlled via diameter-compensated velocity feedforward + outer tension PID loop. Supports both velocity-trim and direct torque modes on the payoff axis.

The design is specifically tuned for the extreme requirements of REBCO/HTS tape:
- Very low tension (typically 1–5 N)
- Extremely low strain tolerance
- High sensitivity to tension spikes, wrinkles, and edge damage
- Need for accurate diameter tracking on both reels

The architecture follows (and modernizes) concepts from Beckhoff’s legacy PackAL winding blocks (PS_Dancer_Control, PS_Wind, GearInDyn) while using current TwinCAT 3 PLCopen motion.

---

## Key Features

- Continuous, bidirectional diameter estimation on both reels using wound-length integration
- Diameter-compensated surface-speed feedforward (critical for constant web speed)
- High-quality tension PID with anti-windup
- Optional direct torque mode on payoff (recommended for best constant-tension performance)
- Built-in tension monitoring + alarms
- Gentle acceleration profiles suitable for delicate tape
- Total length totalizer
- Clear state machine (Stopped / Starting / Running / Stopping / Error)
- Easy to integrate with load-cell input (EL3356 / ELM3xxx recommended)

---

## File Inventory

| File                          | Purpose                                      |
|-------------------------------|----------------------------------------------|
| `README.md`                   | This document                                |
| `DUT_WinderTypes.st`          | Enums and structures (DUTs)                  |
| `FB_DiameterCalculator.st`    | Bidirectional reel diameter estimator        |
| `FB_TensionPID.st`            | Industrial tension PID with anti-windup      |
| `FB_ReelToReelWinder.st`      | Main master/slave winding controller (now with lookup table support) |
| `FB_LookupTable1D.st`         | Reusable 1D CAM-style lookup table with linear interpolation |
| `LookupTables_Usage.md`       | How to characterize, populate, and tune the torque & taper tables |
| `MAIN_Winder_Example.st`      | Usage skeleton + safety layer example        |
| `TwinCAT_Project_Setup.md`    | Hardware, task, scaling, and CoE notes       |

---

## Quick Start

1. Copy the `.st` files into your TwinCAT project (or import as external files).
2. Create the DUTs from `DUT_WinderTypes.st`.
3. Instantiate `FB_ReelToReelWinder` in a real-time task (1–2 ms recommended).
4. Link the two `AXIS_REF` variables to your NC axes (Take-up = Master, Pay-off = Slave).
5. Scale and filter your load-cell signal → `fTensionActual` (Newtons).
6. Tune the parameters in `ST_WinderParams` (start very conservatively).
7. Test at low speed with sacrificial tape first.

See `TwinCAT_Project_Setup.md` for detailed configuration steps.

---

## Recommended Tension & Speed for REBCO

| Parameter                  | Typical Value | Notes |
|----------------------------|---------------|-------|
| Tension setpoint           | 1.5 – 4.0 N   | Depends on tape width & process |
| Max allowable deviation    | ±0.2 – 0.5 N  | Tight control required |
| Line speed                 | 5 – 30 mm/s   | Start much lower during commissioning |
| Acceleration               | 20 – 80 mm/s² | Extremely gentle |
| Tape thickness (effective) | 0.05 – 0.15 mm| Calibrate from actual builds |

**Critical:** Sudden tension drop → possible tape break. Implement fast detection and controlled stop.

---

## Control Modes

### 1. Velocity Mode (both axes)
- Master: Velocity command = line speed
- Slave: Velocity = (Radius_Slave / Radius_Master) × LineSpeed + TensionPID_Trim
- Simple, works well, good starting point.

### 2. Torque Mode on Pay-off (Recommended)
- Master remains velocity-controlled.
- Pay-off drive runs in torque mode.
- Torque_FF = TensionSet × Radius_Slave (converted to drive torque units)
- Tension PID trims the torque command.
- Gives the most constant tension because the motor directly applies force instead of fighting velocity errors.

Switch via `bUseTorqueSlave` input.

---

## Safety & Interlocks (Implement These)

The provided code includes basic monitoring. You **must** add:

- Hard tension limits (min/max) → immediate controlled stop or E-stop
- Tape break detection (rapid tension drop while running)
- Over-length / end-of-tape detection
- Servo following error monitoring (both axes)
- Emergency stop integration (MC_Stop + drive STO)
- Door / guard interlocks
- Manual jog mode with reduced tension limits

---

## Tuning Philosophy for Delicate Tape

1. Start with **very low gains** (especially Ki).
2. Get stable diameter estimation first (critical).
3. Verify surface speed matching at constant diameter before closing tension loop.
4. Add tension loop very gradually.
5. Use torque mode on payoff for best results once basic velocity following is proven.
6. Log everything at high rate (TwinCAT Scope + file writer) during development.

---

## Next Steps & Possible Enhancements

- Add web length encoder on a precision idler (best diameter reference)
- Implement taper tension (reduce setpoint as take-up diameter grows)
- Add “establish tension” pre-load phase before full speed
- Recipe management (different tape widths / target tensions)
- HMI faceplate with trend, diameter display, and manual overrides
- Interleave paper/tape handling
- Vacuum table or cleanroom features

---

## Support & Contact

Developed under a contractor engagement for a client in the HTS magnet / fusion energy sector.
Modify and extend as needed for your machine.

**Always validate mechanical alignment, tape path, and edge guiding before applying tension.**

---

*Version 1.0 – April 2026*