# Pitch control for a 5 MW wind turbine

[![Automated checks](https://github.com/DoubelKiller/wind-turbine-control/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/DoubelKiller/wind-turbine-control/actions/workflows/ci.yml) · [Run locally](#run-the-comparison) · [Simulink models](models/) · [Thesis plots and data](results/) · [Portfolio](https://github.com/DoubelKiller)

**How much more do the blades have to move to hold rotor speed steady?** In three simulations, my frequency-domain PI tuning reduced the RMS rotor speed error by **55–69%** relative to a second fixed PI tuning. The blades travelled **18–26%** further. I chose the first tuning for speed regulation, with increased tower motion as a reason to investigate structural loads next.

**My role.** For my individual BSc thesis at DTU, I modelled the turbine and its flexible tower in Simulink, linearised the plant, tuned the controllers and compared them under identical wind inputs. The portfolio adds a common simulation runner, a Python replay and a [study of 40 additional wind inputs](#follow-up-study-with-40-new-wind-inputs).

![Profile 1 in the Python replay, showing the wind drop, speed error and blade movement](figures/response.svg)

*Near 546 s, the faster recovery of the teal curve coincides with a larger pitch adjustment. The plot shows a short interval of the Python replay. The table below uses the full evaluation windows in Simulink.*

## Control loop

Above rated wind speed, the controller increases pitch when the rotor turns too fast. This reduces aerodynamic torque. Tower motion also changes the wind speed seen by the rotor.

```mermaid
flowchart TD
    W["Wind input"] --> A["Aerodynamics"]
    A -->|Torque| R["Rotor and generator load"]
    R -->|Rotor speed minus rated speed| C["PI with anti-windup"]
    C --> P["Pitch actuator"]
    P -->|Blade angle| A
    A -->|Thrust| T["Tower motion"]
    T -->|Subtract tower velocity from wind| A
```

I linearised the plant at **17.24 m/s, 12.1 rpm and 19.38° pitch**. Both loops cross unity gain below the first tower mode of 2.04 rad/s. The actuator has a 0.10 s time constant, a 0–90° range and an 8°/s rate limit. The controller takes speed error in rad/s and commands pitch in degrees. See the [Simulink diagram](figures/closed-loop.png), [plant parameters](matlab/plant_parameters.m) and [equations in Python](replay.py).

| Fixed PI tuning | Kp | Ki | Integral time | Crossover | Phase margin |
| --- | ---: | ---: | ---: | ---: | ---: |
| [LCD1, frequency design](matlab/design/LCD1_PI.m) | 148.9421 | 55.8162 | 2.67 s | 0.7495 rad/s | 60.0° |
| [Search, candidate ranking](matlab/design/GPT_PI.m) | 165.53 | 7.5068 | 22.05 s | 0.7464 rad/s | 83.1° |

I used ChatGPT to help develop the candidate search, labelled **ChatGPT PI** in the original figures. It scores reference tracking, control effort and stability margins. Its optional wind disturbance term was disabled (`Gv = []`). Wind rejection was therefore outside the search objective. These results compare two fixed tunings.

## Results from the thesis

The error and travel columns list **LCD1 / Search**. Percentages use Search as the baseline. I calculated RMS speed error and integrated the absolute pitch rate over the same window for each pair.

| Simulink input and evaluation window | RMS error (rad/s) | Error reduction | Pitch travel (°) | Extra travel |
| --- | ---: | ---: | ---: | ---: |
| [Steps](results/steps.csv), 160–1120 s | 0.0008221 / 0.0020814 | 60.5% | 15.87 / 13.41 | 18.3% |
| [Profile 1](data/reference.csv), 100–700 s | 0.0087305 / 0.019433 | 55.1% | 319.25 / 256.69 | 24.4% |
| [Profile 2](results/wind2.csv), 100–900 s | 0.0048542 / 0.015758 | 69.2% | 182.99 / 145.45 | 25.8% |

On profile 1, peak absolute tower displacement rose from **97.46 to 125.64 mm**. The increase was about 3 mm on profile 2. [Inspect the tower response and the separate high- and low-wind results](results/).

## Run the comparison

Run commands from the repository root. Choose the path that matches the question you want to check.

### Can I reproduce the trend without MATLAB?

Python 3.9 or later, standard library only.

```sh
python3 replay.py
python3 verify.py
python3 check_slx.py
python3 sweep_report.py --check
```

The [replay](replay.py) integrates the reduced model on [profile 1](data/wind.csv) using fourth-order Runge–Kutta with a 25 ms step. Expect RMS errors near **0.0087440 / 0.0194391 rad/s** and pitch travel near **320.12 / 257.67°**. RMS error and travel agree with the archived Simulink values to within 0.4%. Peak rate differs by up to about 5.3%.

With Make installed, `make check` runs the last three commands. They check the numerical results, inspect both SLX archives for matching plant subsystems and verify the follow-up plot against its CSV. These commands do not launch Simulink. Use `make plot` to regenerate the two SVG charts.

### Can I rerun the six thesis simulations?

Use MATLAB R2025b with Simulink, as in the [automated check](.github/workflows/ci.yml). [View the six recorded simulations](https://github.com/DoubelKiller/wind-turbine-control/actions/runs/51703546333/job/159830426122). The [runner](run_thesis.m) supplies model variables and aligns the logged signals.

```matlab
[metrics, trace] = run_thesis("wind1");
disp(metrics)
check_thesis
```

Use `"wind2"` or `"steps"` to inspect another input. [check_thesis.m](check_thesis.m) runs both tunings on all three inputs, checks the actuator bounds and compares metrics against archived values with explicit tolerances.

Base MATLAB can reproduce the LCD1 gains with `[Kp, Ki, wc, margin] = pitch_design()`. The [original tuning scripts](matlab/design/) additionally require Control System Toolbox. The optional grid search evaluates 48,400 gain pairs and writes plots to a local `files/` directory.

## Follow-up study with 40 new wind inputs

I held both gain pairs fixed and changed only the turbulence. Each controller saw the same wind within each pair. The thesis used seed 7. The follow-up used seeds 101–120 and 201–220.

| Wind family | Pairs | Median RMS error reduction | Median extra pitch travel |
| --- | ---: | ---: | ---: |
| Profile 1 | 20 | 51.8% | 23.9% |
| Profile 2 | 20 | 70.4% | 30.2% |

LCD1 reduced error and increased travel in **40 of 40 pairs**. Peak absolute tower displacement increased in **39 of 40**. The exception was profile 1, seed 106. I calculated the percentage changes within each pair before taking the median.

![Each point shows the change in pitch travel and speed error for a paired wind input](figures/wind-sweep.svg)

[Paired CSV](results/wind-sweep.csv) · [Chart calculation](sweep_report.py) · [Recorded Simulink run](https://github.com/DoubelKiller/wind-turbine-control/actions/runs/51702585810)

To regenerate all 80 simulations in MATLAB with Simulink, run [wind_sweep.m](wind_sweep.m) and save a separate file for comparison.

```matlab
trials = wind_sweep();
writetable(trials, 'sweep-local.csv')
```

## Scope and sources

These simulations use synthetic wind, an empirical power coefficient, a local thrust approximation and one tower mode. The results describe speed regulation and actuator motion in this model. Field performance, fatigue life and energy yield remain untested.

The two models, tuning scripts and selected figures come from my individual BSc thesis, *Modellering og regulering af en vindmølle*, submitted 26 June 2026. I adapted the parameter setup and wind generators from the project scripts.

- J. Jonkman et al., *Definition of a 5-MW Reference Wind Turbine for Offshore System Development*, NREL/TP-500-38060, 2009. Reference turbine.
- L. C. Henriksen, *Model Predictive Control of a Wind Turbine*, DTU, IMM-M.Sc.-2007-41, 2007. The turbulence filter approximates curves in Figure 2.2.

[Ask a technical question in a public GitHub issue](https://github.com/DoubelKiller/DoubelKiller/issues/new)
