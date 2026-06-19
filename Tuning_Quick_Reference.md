# REBCO Winding – Tuning Quick Reference

> **Notice:** Paraphrased/simulated documentation for portfolio use. Developed under a contractor
> engagement for a client in the HTS magnet / fusion energy sector. Client name and proprietary
> details removed per NDA. Parameter values are representative examples only; calibrate on the
> actual machine and material before use.

**Date:** 2026-04

---

## Starting Parameter Set (Conservative)

| Parameter                  | Recommended Start | Unit     | Notes |
|----------------------------|-------------------|----------|-------|
| `fLineSpeedMax`            | 15–25             | mm/s     | Increase only after stable |
| `fLineSpeedDefault`        | 5–10              | mm/s     | Commissioning speed |
| `fTensionSetDefault`       | 1.8–2.8           | N        | Depends on tape width |
| `fTensionMax`              | 6–8               | N        | Hard limit |
| `fTensionMin`              | 0.3–0.5           | N        | Hard limit |
| `fTensionAlarmTol`         | 0.3–0.5           | N        | Alarm / slow down threshold |
| `fTapeThickness`           | Measure           | mm       | Critical – wind known length & back-calculate |
| `fCoreDiaTakeUp`           | Measure           | mm       | |
| `fCoreDiaPayOff`           | Measure           | mm       | |
| `fInitialDiaTakeUp`        | Measure           | mm       | At start of run |
| `fInitialDiaPayOff`        | Measure           | mm       | At start of run |
| `fAxisVelScale`            | Measure           | —        | Most important scaling constant |
| `fAccel`                   | 20–50             | mm/s²    | Very gentle |
| `fDecel`                   | 40–80             | mm/s²    | |
| `fKpTension`               | 0.4–0.7           | —        | Start low |
| `fKiTension`               | 0.04–0.10         | —        | Add after Kp is stable |
| `fKdTension`               | 0.0               | —        | Usually not needed |
| `fTensionTrimMax`          | 8–15              | mm/s or Nm | Max correction authority |

---

## Commissioning Order (Strict Sequence)

1. **Mechanical validation** — tape path, alignment, edge guides, idler wrap angles
2. **Axis power & jogging** — both reels move correctly, no binding
3. **Diameter calculator validation** — wind/unwind known length → compare calculated vs measured OD
4. **Open-loop velocity matching** — run both in velocity mode, no tension loop. Web should stay slack but not sag badly.
5. **Close tension loop (velocity trim mode)** — Kp only, very low. Increase until stable.
6. **Add integral** — very small steps. Watch for oscillation.
7. **Switch payoff to torque mode** — start with pure feedforward, then add small trim.
8. **Gradual speed increase** — 5 → 10 → 15 → 25 mm/s while watching tension trace.
9. **Add safety layers** — tape break detection, hard limits, E-stop unwind.

---

## Scope View – What Good Looks Like

- Tension actual should track setpoint within ±0.2–0.4 N at steady state (after tuning).
- During speed ramps, small controlled deviation is normal (feedforward helps a lot).
- Diameter curves should be smooth and match physical measurements.
- No high-frequency oscillation in tension or velocity commands.

**Bad signs:**
- Sustained oscillation in tension → reduce Ki or Kp
- Large steady-state error → increase Ki slightly
- Tension spikes on speed changes → improve feedforward (radius calc) or slow ramps
- Diameter drifting from reality → fix length source (add web encoder)

---

## Torque Mode Scaling (Pay-off)

Approximate relationship:

```
Torque (Nm) ≈ Tension (N) × Radius (m) × (1 / GearRatio) × Efficiency
```

You will need to determine the exact multiplier experimentally:
1. Apply known tension with a weight or spring scale.
2. Read the torque actual from the drive.
3. Calculate the conversion constant.

Store this constant and apply it when computing `fTorqueSlaveCmd`.

---

## Useful Filters

- Tension signal: 1st order low-pass, 8–12 Hz cutoff typical.
- Diameter: No additional filtering needed if length source is clean.
- Velocity feedforward: Consider rate-limiting the radius ratio change if reels are very small.

---

## Emergency / Recovery Actions

- Sudden tension drop while running → assume tape break → controlled stop + alert operator
- Tension rising uncontrollably → immediate master stop + slave torque reduction or unwind
- Loss of encoder feedback → freeze velocity commands + alarm

---

Keep this sheet printed near the machine during commissioning.

Good luck — this application rewards patience and methodical tuning.