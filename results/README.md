# From controller design to tower motion

[Back to the project](../README.md) · [Run the models](../run_thesis.m) · [Regression checks](../check_thesis.m)

These are figures and simulation results from my DTU bachelor’s thesis. The original plots use Danish labels. Blue represents LCD1 and orange represents the controller labelled **ChatGPT PI**, called **Search** in the code.

## 1. Why I kept the crossover below the tower mode

Including tower motion introduces a resonance near 2.04 rad/s. Both controllers cross unity gain near 0.75 rad/s. The phase margin increases from 60° to 83° with the Search tuning. Its slower integral action also changes how it rejects wind disturbances.

| Open-loop frequency response | Closed-loop reference step |
| --- | --- |
| [![Bode magnitude and phase for both controllers](../figures/bode.png)](../figures/bode.png) | [![Speed reference step comparing the two PI controllers](../figures/step-response.png)](../figures/step-response.png) |

The reference step above tests the linear model. The experiments below change the wind input to the nonlinear turbine while the speed reference stays fixed.

## 2. Wind steps isolate the transient

![Staircase wind input and full rotor speed response over 1120 seconds](../figures/wind-steps.png)

The wind rises from 17.24 to 18.74 m/s in 0.5 m/s increments and then returns in three steps. Each of the seven plateaus lasts 160 s. After each change, LCD1 brings rotor speed back to the reference sooner. At steady state the two controllers require almost the same blade angle.

**Figure 38 and Table 7** · [Original metrics](steps.csv) · The evaluation starts at 160 s on a 50 ms grid.

## 3. Profile 1 tests successive gusts

![Original Figure 41 with wind speed and rotor speed for both controllers](../figures/wind-1.png)

The largest underspeed occurs as the wind falls near 546 s. The [Python detail view](../figures/response.svg) shows the additional blade movement behind LCD1’s faster recovery.

![Original Figure 44 with fore–aft displacement and tower velocity over a 40 second interval](../figures/tower-motion.png)

The most pronounced tower excursion occurs earlier, near 161 s. Maximum absolute displacement reaches 125.64 mm with LCD1 and 97.46 mm with Search.

**Figures 41 and 44, Table 8** · [Thesis values](../data/reference.csv) · [Wind generator](../matlab/wind_profile_1.m) · [14,001 archived wind samples](../data/wind.csv), spaced by 50 ms and rounded to five decimal places.

## 4. Profile 2 moves away from the design point

![Original Figure 45 showing low and high wind intervals over 900 seconds](../figures/wind-2.png)

I varied the mean wind from the 17.24 m/s operating point towards 14.90 and 23.30 m/s, then returned to the starting point. I calculated the speed error separately for samples below and above the operating point, leaving a 0.5 m/s band on either side.

| Wind samples | LCD1 RMS error (rad/s) | Search RMS error (rad/s) |
| --- | ---: | ---: |
| Below 16.74 m/s | 0.0065594 | 0.018967 |
| Above 17.74 m/s | 0.0022141 | 0.011763 |

The high-wind samples show the largest relative reduction in RMS speed error. The overall peak tower displacements for the two designs are close, at 114.67 and 111.83 mm.

**Figure 45, Table 9 and §8** · [Full profile](wind2.csv) · [Low and high wind subsets](wind2-by-speed.csv) · [Wind generator](../matlab/wind_profile_2.m). The runner generates the input from the final script. An earlier saved workspace used different wind levels.

Each profile uses 12,000 uniformly spaced output samples over its full duration (700 or 900 s). I exclude the first 100 s when calculating the metrics. The code differentiates actual pitch on the full grid, then integrates the absolute rate over the evaluation window. I report travel over continuous windows because the wind subsets can contain gaps.

## 5. Independent checks

With blade pitch held fixed, the steady thrust increment of 87,537.5 N divided by the equivalent tower stiffness predicts **48.35 mm** displacement. The original open-loop simulation settled at **48.34 mm** (Table 5). This checks the static force balance.

For profile 1 I also compared the original results with a separate fixed-step simulation. RMS error and travel agree within 0.4%. Peak values are more sensitive to the solver and output interpolation. The largest relative discrepancy is about 5.3%.

| Metric | Simulink LCD1 | Simulink Search | Python LCD1 | Python Search |
| --- | ---: | ---: | ---: | ---: |
| RMS speed error, rad/s | 0.0087305 | 0.019433 | 0.0087440 | 0.019439 |
| Total pitch travel, ° | 319.25 | 256.69 | 320.12 | 257.67 |
| Peak absolute pitch rate, °/s | 2.4076 | 2.1274 | 2.4885 | 2.2393 |
| Peak absolute tower displacement, m | 0.12564 | 0.097456 | 0.12655 | 0.10133 |

[Return to the project](../README.md)
