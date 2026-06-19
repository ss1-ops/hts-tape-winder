# Lookup Tables (CAM-style) for REBCO Winding

> **Notice:** Paraphrased/simulated documentation for portfolio use. Developed under a contractor
> engagement for a client in the HTS magnet / fusion energy sector. Client name and proprietary
> details removed per NDA. Parameter values are representative examples only; calibrate on the
> actual machine and material before use.

**File:** `FB_LookupTable1D` + integration in `FB_ReelToReelWinder`  
**Version:** 1.0  
**Date:** 2026-04

---

## Why Use Lookup Tables?

The geometric model (`Torque = Tension × Radius`) is a good first approximation, but real winding machines always deviate from theory.

A 1D lookup table lets you **empirically correct** the feedforward using real data collected from your actual machine and tape. This is one of the highest-leverage improvements you can make for tension stability on REBCO.

### Primary Use Cases (in order of value)

| Priority | Table | X Axis | Y Axis | Typical Benefit |
|----------|-------|--------|--------|-----------------|
| 1 (Highest) | **Torque Correction** | Payoff diameter (mm) | Additional torque (Nm or drive units) | Large reduction in tension variation |
| 2 | **Taper Tension** | Take-up diameter or length | Desired tension (N) | Controlled build quality, reduced edge damage |
| 3 | Velocity Ratio Trim | Diameter or speed | Velocity offset | Fine slip/creep compensation |

---

## The Two Tables Provided

### 1. Torque Feedforward Correction Table (`stTorqueCorrection`)

**Purpose:** Add (or subtract) a diameter-dependent torque offset on the payoff axis when running in torque mode.

**How it works:**
- Base command = `EffectiveTension × Radius × ScaleFactor`
- Correction = value looked up from table at current payoff diameter
- Final torque = Base + Correction + PID_trim

This table is **extremely powerful** because it captures all the non-ideal effects:
- Friction variation with load
- Interleave compression
- Motor + drive losses
- Slight changes in effective radius due to tape stack compliance

### 2. Taper Tension Table (`stTaperTension`)

**Purpose:** Define a completely custom (non-linear) tension vs. build-up profile.

**How it works:**
- Instead of the simple linear taper in `ST_WinderParams`, the table directly outputs the desired tension setpoint.
- Much more flexible (you can have flat, stepped, or curved profiles).

---

## How to Populate the Tables (Commissioning Method)

### Recommended Procedure (Torque Correction Table)

1. **Start with the table disabled** (`bUseTorqueTable := FALSE`).
2. Run the machine at constant low speed with a **constant tension setpoint** using only the basic `Tension × Radius` feedforward + PID.
3. Use TwinCAT Scope to record:
   - Payoff diameter (calculated or measured)
   - Actual torque command being sent to the drive (or torque actual if available)
   - Tension error (or tension actual vs setpoint)
4. At several stable diameter points, note what extra torque was needed to keep tension on target.
5. Enter those (Diameter, ExtraTorque) pairs into the table.
6. Enable the table and verify tension variation is reduced.
7. Repeat at 2–3 different line speeds if behavior changes significantly with speed.

### Example Data Collection Points

| Payoff Diameter (mm) | Observed Extra Torque Needed | Notes |
|----------------------|------------------------------|-------|
| 62                   | +0.015                       | Near core, higher friction |
| 85                   | +0.007                       |       |
| 110                  | +0.001                       |       |
| 135                  | -0.004                       | Larger radius, different losses |
| 155                  | -0.008                       |       |

---

## Table Rules & Best Practices

- **X values must be strictly increasing** (the FB will reject the table if not).
- Use **diameter** as X for both tables in most cases (easiest to measure and most physically meaningful).
- 6–12 points is usually plenty. More than 16–20 is rarely needed.
- Always start with `bClampOutput := TRUE`.
- Keep the table in the same units as your torque command (very important).
- Store different tables per tape width / supplier / interleave type if behavior changes significantly.

---

## Implementation Details

The lookup is performed every cycle in `FB_ReelToReelWinder`:

```iecst
fbTorqueTable(
    stTable := stParams.stTables.stTorqueCorrection,
    fInput  := fRadiusS * 2.0,     // Payoff diameter
    bReset  := bReset
);
```

The result (`fbTorqueTable.fOutput`) is added directly to the torque command when torque mode is active **and** `bUseTorqueTable` is TRUE.

The same pattern is used for the taper table, which can completely replace the tension setpoint.

---

## Diagnostics

Both lookup FBs expose:
- `bValid` — Table passed validation and is usable
- `nErrorCode` / `sError` — Useful during development

You can monitor these on the HMI or Scope during table commissioning.

---

## Future Enhancements (if needed later)

- 2D tables (diameter + speed)
- Automatic table learning / self-tuning (advanced)
- Table switching based on recipe or tape type
- Spline interpolation instead of linear (rarely required)

---

## Quick Checklist Before Enabling Tables

- [ ] Table has at least 2 points
- [ ] X values are strictly increasing
- [ ] Units of Y match what the drive expects
- [ ] You have validated the table with Scope data, not just theory
- [ ] `bUseTorqueTable` / `bUseTaperTable` flags are set correctly
- [ ] You have a way to reload or edit tables without recompiling (recipe system or parameter file)

---

This feature turns a "good" tension control system into an excellent one for demanding materials like REBCO.

Document version 1.0 – April 2026