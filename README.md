# Wind turbine pitch control

[![Automated checks](https://github.com/DoubelKiller/wind-turbine-control/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/DoubelKiller/wind-turbine-control/actions/workflows/ci.yml) · [Engineering portfolio](https://github.com/DoubelKiller)

**Eduard Lych · BSc thesis in Electrical Engineering · DTU · 20 ECTS · June 2026**

How much extra blade movement does it take to hold a 5 MW wind turbine at rated speed? I built a nonlinear model in Simulink, added tower motion and compared two fixed PI pitch controllers. My frequency-domain design reduced RMS rotor speed error by **55–69%** across three simulated wind tests. The blades travelled **18–26%** further.

[Simulink models](models/) · [Run the comparison](#run-the-comparison) · [Thesis results](results/) · [40 new inputs](#follow-up-study-with-40-new-wind-inputs) · [Python replay](replay.py)

![Wind speed, rotor speed error and blade pitch during a drop in wind speed](figures/response.svg)

*At 546 s the rotor with the teal controller is almost back at rated speed. The other rotor is still about 0.066 rad/s below target. This 80 s window comes from the independent Python replay of wind profile 1.*

## The control problem

Above rated wind speed, pitching the blades reduces aerodynamic torque. I used the NREL 5 MW reference turbine as the starting point and modelled the rotor, generator load, pitch actuator and first fore–aft tower mode. The actuator has a 0.10 s time constant and a rate limit of ±8°/s.

![Original Simulink closed loop with PI controller, pitch actuator, aerodynamics, rotor and tower feedback](figures/closed-loop.png)

*The lower loop feeds tower velocity back into the wind seen by the rotor. As the tower moves downwind, the relative wind speed falls. [See the aerodynamic subsystem](figures/aerodynamics.png).*

I linearised the model at **17.24 m/s**, **12.1 rpm** and **19.38°** blade pitch. Both controllers cross unity gain well below the tower mode at 2.04 rad/s. Their integral times differ by a factor of eight, which explains why one corrects sustained speed errors faster.

| PI controller | Kp | Ki | Integral time | Crossover | Phase margin |
| --- | ---: | ---: | ---: | ---: | ---: |
| [LCD1 · frequency design](matlab/design/LCD1_PI.m) | 148.9421 | 55.8162 | 2.67 s | 0.7495 rad/s | 60.0° |
| [Search · candidate ranking](matlab/design/GPT_PI.m) | 165.53 | 7.5068 | 22.05 s | 0.7464 rad/s | 83.1° |

I used ChatGPT to help develop the second tuning method. It ranks PI candidates on transient response, controller effort and stability margins. The original figures label this controller **ChatGPT PI**. Both models run a conventional fixed PI law using speed error in rad/s and pitch in degrees.

## Results from the thesis

I applied each input to both controllers. Percentages use the Search controller as the baseline. Each row compares the same evaluation window within that test.

| Simulink experiment | RMS error, LCD1 / Search (rad/s) | Error reduction | Pitch travel, LCD1 / Search (°) | Extra travel |
| --- | ---: | ---: | ---: | ---: |
| [Wind steps](results/steps.csv) | 0.0008221 / 0.0020814 | 60.5% | 15.87 / 13.41 | 18.3% |
| [Wind profile 1](data/reference.csv) | 0.0087305 / 0.019433 | 55.1% | 319.25 / 256.69 | 24.4% |
| [Wind profile 2](results/wind2.csv) | 0.0048542 / 0.015758 | 69.2% | 182.99 / 145.45 | 25.8% |

**My choice was LCD1.** Speed regulation was the main objective. The cost was most visible in the tower response to profile 1, where peak displacement rose from 97.46 to 125.64 mm. On profile 2 the gap narrowed to about 3 mm. Evaluating fatigue life would require more wind realisations and structural load data.

[Inspect all three time histories, the Bode plot and tower response →](results/)

## Follow-up study with 40 new wind inputs

In **all 40 pairs**, LCD1 reduced RMS rotor speed error and increased pitch travel. The size of that trade-off depended on the wind profile. The median reduction in speed error was **51.8%** for profile 1 and **70.4%** for profile 2.

![Each point compares the two PI controllers on one additional turbulent wind input](figures/wind-sweep.svg)

[Download the paired results](results/wind-sweep.csv) · [See the 80 Simulink runs](https://github.com/DoubelKiller/wind-turbine-control/actions/runs/51702585810) · [Calculation and plot](sweep_report.py)

For this post-thesis study I kept both gain pairs fixed and changed only the turbulence. [The study](wind_sweep.m) uses 20 new random seeds for each of the two wind profiles, with the same input for both controllers. The original seed 7 remains reserved for the thesis. Seeds 101–120 drive profile 1 and 201–220 drive profile 2. Run `trials = wind_sweep()` or open the [Simulink study](https://github.com/DoubelKiller/wind-turbine-control/actions/workflows/wind-sweep.yml).

Each dot represents one wind input, with both controllers evaluated over the same time window. I computed the percentage change within each pair before taking the median. Peak tower displacement was higher with LCD1 in 39 of 40 pairs. This measures sensitivity to the simulated turbulence within two mean wind profiles. Field loads and fatigue life remain open questions.

The [candidate search](matlab/design/GPT_PI.m) used reference tracking, control effort and stability margins. Its optional wind disturbance term was disabled (`Gv = []`). The wind tests therefore assess disturbance rejection on a different objective from the one used to rank candidates. The comparison applies to these two fixed designs.

## Run the comparison

### MATLAB and Simulink

From the repository root in MATLAB R2025b with Simulink, run

```matlab
[metrics, trace] = run_thesis("wind1");
disp(metrics)
plot(trace.LCD1.time_s, [trace.LCD1.error_rad_s trace.Search.error_rad_s])
xlabel('Time (s)')
ylabel('Rotor speed error (rad/s)')
legend('LCD1','Search')
grid on
```

- Replace `"wind1"` with `"wind2"` or `"steps"` for the other experiments. Run `check_thesis` to check all six simulations against the archived results.
- [run_thesis.m](run_thesis.m) prepares the [parameters](matlab/plant_parameters.m), supplies the wind series and stop time to each model and aligns the logged signals. It needs no saved MATLAB workspace.
- Explore the original [LCD1 model](models/HERE_dynamik_PI.slx) and [Search model](models/HERE_dynamik_GPT.slx). Run them through the entry point above to supply their workspace variables.
- Run `[Kp, Ki, wc, margin] = pitch_design()` in base MATLAB to reproduce the gain calculation. The two original [design scripts](matlab/design/) additionally require Control System Toolbox. The optional grid search evaluates 48,400 gain pairs and saves plots under `files/` in its working directory.

### Python without MATLAB

Python 3.9 or later and the standard library are enough to replay profile 1.

```sh
python3 replay.py
python3 verify.py
python3 check_slx.py
```

[replay.py](replay.py) integrates the reduced model with fourth-order Runge–Kutta at a 25 ms step. [verify.py](verify.py) checks the linear design, tower force balance, actuator limits and nonlinear metrics. [check_slx.py](check_slx.py) checks the gains, signal names and five shared plant subsystems inside both model files. Use `make plot` to regenerate both charts.

## Source and scope

My individual DTU thesis, *Modellering og regulering af en vindmølle*, was submitted on 26 June 2026. The models, design scripts and [selected thesis figures](results/) come from that project. I removed the local computer username from the model metadata and kept the block definitions intact. The wind generators and parameter setup are adapted from the project scripts. The common runner, automated checks and Python replay were added for this repository.

The results describe a reduced-order simulation with synthetic wind, an empirical power coefficient and a local thrust approximation. They do not establish field performance or structural lifetime.

- J. Jonkman et al., *Definition of a 5-MW Reference Wind Turbine for Offshore System Development*, NREL/TP-500-38060, 2009.
- L. C. Henriksen, *Model Predictive Control of a Wind Turbine*, DTU, IMM-M.Sc.-2007-41, 2007. The turbulence filter uses approximations to the curves in Figure 2.2.
