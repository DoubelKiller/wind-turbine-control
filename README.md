# Wind turbine pitch control

[![Automated checks](https://github.com/DoubelKiller/wind-turbine-control/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/DoubelKiller/wind-turbine-control/actions/workflows/ci.yml) · [Engineering portfolio](https://github.com/DoubelKiller)

**Eduard Lych · BSc Electrical Engineering · Technical University of Denmark · June 2026**  
MATLAB · Simulink · PI tuning · Nonlinear simulation · Python

How much blade movement is it worth spending to keep a turbine at rated speed? In my bachelor’s project I modelled a 5 MW turbine above rated wind speed and tuned two pitch controllers. On the same synthetic wind profile, the controller with stronger integral action reduced RMS rotor speed error by **55.1%** and increased cumulative pitch travel by **24.4%**.

[Run the comparison](#run-the-comparison) · [MATLAB design](pitch_design.m) · [Python model](replay.py) · [Thesis results](data/reference.csv)

![Simulated wind, rotor speed error and actual blade pitch from 500 to 580 seconds for both PI designs](figures/response.svg)

*The shaded interval shows the response to falling wind. Near 546 s, the controller in teal has already reduced blade pitch enough to bring the rotor almost back to rated speed. The dashed curve is still about 0.066 rad/s below target. The chart comes from the Python replay.*

## Why the two controllers behave differently

At **17.24 m/s** wind speed the rotor turns at **12.1 rpm** with a pitch angle of **19.38°**. If the rotor speeds up, the controller increases pitch to shed aerodynamic torque. I included an actuator time constant of 0.10 s, a pitch-rate limit of ±8°/s and one fore–aft tower mode. Tower velocity changes the wind speed seen by the rotor.

I linearised the model around this operating point and kept both gain crossovers below the tower mode at 2.04 rad/s. The two designs have almost the same crossover, yet their integral times differ by a factor of eight.

| Tuning method | Kp | Ki | Integral time | Crossover | Phase margin |
| --- | ---: | ---: | ---: | ---: | ---: |
| LCD1 · frequency-domain design | 148.9421 | 55.8162 | 2.67 s | 0.7495 rad/s | 60.0° |
| Search · candidate comparison | 165.53 | 7.5068 | 22.05 s | 0.7464 rad/s | 83.1° |

The search used ChatGPT to help compare PI candidates for overshoot, settling, controller effort and stability margin. Both controllers run a fixed PI law on the rotor speed error in rad/s, with output in degrees. The longer integral time makes the search design slower to correct sustained disturbances.

## What changed in simulation

The table compares the original Simulink results with an independent Python implementation of the same reduced model. Each pair uses the same 700 s synthetic input. The first 100 s are excluded from the metrics.

| Metric | Simulink LCD1 | Simulink Search | Replay LCD1 | Replay Search |
| --- | ---: | ---: | ---: | ---: |
| RMS speed error, rad/s | 0.0087305 | 0.019433 | 0.0087440 | 0.019439 |
| Total pitch travel, ° | 319.25 | 256.69 | 320.12 | 257.67 |
| Peak absolute pitch rate, °/s | 2.4076 | 2.1274 | 2.4885 | 2.2393 |
| Peak absolute tower displacement, m | 0.12564 | 0.097456 | 0.12655 | 0.10133 |

I chose LCD1 because the priority was rotor speed regulation. Its peak tower displacement was also **28.9% larger** in this test. For a design focused on structural lifetime, I would evaluate fatigue loads over multiple wind realisations. Pitch travel alone cannot establish component wear.

**A separate physical consistency check.** With pitch held fixed, the steady thrust increment of 87,537.5 N divided by the equivalent tower stiffness predicts **48.35 mm** displacement. The original open-loop simulation settled at **48.34 mm**. This checks the static force balance within the model.

## Run the comparison

Use Python 3.9 or later. All Python calculations and the SVG plot use the standard library.

```sh
python3 replay.py
make check
make plot
```

- [The replay](replay.py) evaluates the empirical power coefficient on a bilinear lookup grid, computes rotor torque and thrust, then integrates rotor speed, blade pitch, the PI integrator and tower motion with fourth-order Runge–Kutta at a 25 ms step.
- [The checks](verify.py) recalculate both crossover frequencies and margins, the tower force balance, actuator limits and the four metrics for each tuning. The RMS error and travel match the published table to within 0.4% relative difference. The largest peak discrepancy is about 5.3%. The integration and output sampling differ from Simulink.
- [The plot](plot.py) shows an 80 s window. Metrics use the full evaluation interval on a 12,000-point uniform grid over 700 s. Travel is the trapezoidal integral of absolute pitch rate estimated from actual pitch.
- In MATLAB, run `[Kp, Ki, wc, margin] = pitch_design()` to repeat the LCD1 calculation. GitHub Actions runs the Python checks and regenerates the chart.

## Evidence and scope

My thesis, *Modellering og regulering af en vindmølle*, covers the operating point in §3, the synthetic input in §5.1, the tower check in Table 5, the linearised plant in Eq. 100, PI tuning in Table 6 and the original results in Table 8. [The wind series](data/wind.csv) contains the project’s synthetic test input sampled every 50 ms from 0 to 700 s, rounded to five decimal places. The PI calculation adapts my MATLAB work. The portable solver, checks and chart were added for this repository.

The model uses parameters from Jonkman et al., *Definition of a 5-MW Reference Wind Turbine for Offshore System Development*, NREL/TP-500-38060 (2009), an empirical power coefficient and a local thrust approximation. The results describe one simulated scenario. No field measurements, full aeroelastic validation or turbine deployment are claimed.
