# TwinCAT 3 Project Setup Guide
## REBCO Tape Reel-to-Reel Winding System

> **Notice:** Paraphrased/simulated documentation for portfolio use. Developed under a contractor
> engagement for a client in the HTS magnet / fusion energy sector. Client name and proprietary
> details removed per NDA. Parameter values are representative examples only; calibrate on the
> actual machine and material before use.

**Target:** HTS Tape Reel-to-Reel Winding Table  
**Version:** 1.0

---

## 1. Hardware Recommendations

### Servo Drives & Motors
- Beckhoff AX5xxx or AX8xxx series EtherCAT drives (excellent for this application)
- Low-inertia, high-resolution feedback motors on both reels
- Pay-off axis must be capable of smooth low-speed torque control

### Tension Feedback (Critical)
**Strongly recommended:**
- Beckhoff **EL3356** or **EL3356-0010** (24-bit precision strain gauge)
- Or **ELM3xxx** / **ELM35xx** series for even higher performance

**Alternative (acceptable):**
- EL3102 / EL3122 with external signal conditioner (lower resolution)

**Load Cell Requirements for REBCO:**
- Full-scale range chosen so operating tension is 20–60% of sensor capacity
- High stiffness, low creep
- Consider dual load cells averaged for best signal quality

### Web Speed Reference (Best Practice)
Add a precision encoder on a low-inertia, low-wrap idler roller between the reels.  
Use this as the primary length/speed source instead of integrating motor velocity. This dramatically improves diameter accuracy.

---

## 2. TwinCAT Project Structure

```
MyWinderProject/
├── Motion/
│   ├── NC-Configuration
│   │   ├── Axis 1 - TakeUp (Master)
│   │   └── Axis 2 - PayOff  (Slave)
├── PLC/
│   ├── GVLs
│   ├── DUTs          ← Import DUT_WinderTypes.st
│   ├── POUs
│   │   ├── FB_DiameterCalculator
│   │   ├── FB_TensionPID
│   │   ├── FB_ReelToReelWinder
│   │   └── MAIN_Winder
│   └── Libraries
│       └── Tc2_MC2 (or Tc3_Motion)
└── EtherCAT
    └── Terminals (EL3356, drives, etc.)
```

---

## 3. Axis Configuration (NC)

For both axes:

1. Create two **PTP** axes (or use the velocity interface).
2. Link to the correct EtherCAT drive.
3. **Scaling** — this is the most common source of problems:
   - Set position/velocity scaling so that axis velocity units are easy to convert to motor rev/s.
   - Document your `fAxisVelScale` value clearly.
4. Enable **velocity interface** if you will command velocity directly.
5. For torque mode on payoff:
   - Configure the drive for **torque mode** (usually via CoE startup list or object 0x6060).
   - Map the torque setpoint object (commonly 0x6071) to a PLC variable.

---

## 4. Task Configuration

- Create a dedicated **Motion** task.
- Recommended cycle time: **1 ms** or **2 ms** (highest priority after safety).
- Assign the winder FB and all motion blocks to this task.
- Keep the load-cell acquisition and filtering in the same task or a very fast task.

---

## 5. Load Cell Integration (EL3356 Example)

1. Add the terminal to the EtherCAT tree.
2. Use **Beckhoff calibration** (preferred) or implement linear scaling in PLC:
   - `Tension_N = (RawValue - ZeroOffset) * ScaleFactor`
3. Apply a **low-pass filter** (Tc3_Filter library or simple 1st-order IIR).
   - Cutoff: 5–15 Hz typical for tension loops on tape lines.
   - Do **not** filter so heavily that the loop becomes unstable.

Example simple filter (if not using library):

```iecst
fTensionFiltered := 0.92 * fTensionFiltered + 0.08 * fTensionRaw;
```

---

## 6. Direction & Sign Conventions

This is critical. Before closing any loops:

1. Jog master forward → tape should move in the process direction.
2. Jog slave forward → tape should also move in the same direction (or adjust signs in FB).
3. Verify that positive velocity on master produces positive `fDeltaLength`.
4. When master velocity is positive, slave velocity command should normally also be positive in the same coordinate system.

If the slave runs the wrong way, invert the sign in the velocity or torque command inside `FB_ReelToReelWinder`.

---

## 7. Torque Mode on Pay-off (Recommended Path)

1. Configure drive for Cyclic Synchronous Torque (CST) mode.
2. Map torque setpoint.
3. In the FB, when `bUseTorqueSlave = TRUE`:
   - Master stays in velocity.
   - You write `fTorqueSlaveCmd` to the mapped torque variable.
4. Start with pure feedforward (`fVelSlaveTrim` contribution very small or zero).
5. Add the tension PID trim gradually.

**Torque scaling rule of thumb:**
`Torque (Nm) ≈ Tension (N) × Radius (m) × Efficiency × GearRatio`

You will need to determine the exact conversion factor experimentally on your machine.

---

## 8. Initial Commissioning Sequence (Do Not Skip)

1. **Mechanical checkout** — perfect tape path alignment, no edge contact, low wrap angles on sensitive idlers.
2. **Power & enable axes** — verify both axes can be powered and jogged independently with no tension.
3. **Diameter calculators** — load known starting diameters, wind/unwind a measured length of tape, verify calculated diameters match physical measurement.
4. **Open-loop speed matching** — run both reels in velocity mode with tension loop disabled. Verify web does not sag or stretch excessively.
5. **Close tension loop very gently** — start with Kp only, very low value.
6. **Add Ki** slowly.
7. **Switch to torque mode** on payoff once basic velocity following is solid.
8. **Increase speed** in small steps while monitoring tension trace on Scope.

---

## 9. Recommended TwinCAT Scope Signals

Log at the motion task rate:

- Master actual velocity
- Slave actual velocity (or torque actual)
- Tension setpoint vs actual (most important)
- Calculated diameters (both)
- Tension PID output
- Length total
- Following error on both axes

---

## 10. Known Limitations & Future Improvements

- Current length integration uses motor velocity. Replace with web encoder when available.
- No automatic reel change / splice logic yet.
- No interleave paper handling.
- No taper tension curve editor (simple linear implemented).
- No automatic tension calibration routine.

---

## 11. Safety Reminder

REBCO tape is extremely expensive and fragile.  
A single tension spike or misalignment event can destroy hundreds of meters of material.

**Never** rely solely on the software limits in this FB.  
Implement hardwired or safety-PLC tension limits and emergency unwind capability.

---

Document version 1.0 – April 2026