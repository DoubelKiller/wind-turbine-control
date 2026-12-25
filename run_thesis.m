function [metrics, trace] = run_thesis(scenario, seed)
%RUN_THESIS Simulate both controller designs on an identical wind input.
%   [metrics, trace] = run_thesis("wind1")  % Table 8
%   [metrics, trace] = run_thesis("wind2")  % Section 7.6
%   [metrics, trace] = run_thesis("steps")  % Table 7
%   Pass a second argument to vary turbulence only. Seed 7 is the thesis case.
%   trace.LCD1 and trace.Search contain the aligned signals in SI units
%   except for blade angles (degrees).

arguments
    scenario (1,1) string {mustBeMember(scenario,["wind1","wind2","steps"])} = "wind1"
    seed (1,1) double {mustBeInteger,mustBeNonnegative,mustBeLessThan(seed,4294967296)} = 7
end
root = fileparts(mfilename('fullpath'));
originalPath = path;
restore = onCleanup(@() path(originalPath));
addpath(fullfile(root,'models'),fullfile(root,'matlab'));
p = plant_parameters();

% I keep the sampling grids and evaluation windows from the thesis.
switch scenario
    case "wind1"
        [time, speed] = wind_profile_1(seed);
        grid = linspace(0,time(end),12000)';
        start = 100;
    case "wind2"
        [time, speed] = wind_profile_2(seed);
        grid = linspace(0,time(end),12000)';
        start = 100;
    case "steps"
        levels = 17.24 + [0 0.5 1 1.5 1 0.5 0]';
        time = (0:0.05:1120)';
        speed = levels(min(1 + floor(time/160),numel(levels)));
        grid = time;
        start = 160;
end
p.wind_ts = timeseries(speed,time);
trace.input = table(time,speed,'VariableNames',{'time_s','wind_m_s'});
trace.start_s = start;
models = {'HERE_dynamik_PI','HERE_dynamik_GPT'};
suffix = {'','_gpt'};
design = ["LCD1";"Search"];
values = zeros(2,4);

for i = 1:2
    simOut = simulate_design(models{i},p,time(end));
    signal = @(name) align_signal(simOut.get([name suffix{i}]),grid);
    omega = signal('omega_sim_ol_tower');
    beta = signal('beta_sim_cl');
    ref = signal('beta_ref_sim_cl');
    tower = signal('tower_y_sim');
    wind = signal('vind');
    rate = gradient(beta,grid);
    error = omega - p.Omega0;

    trace.(design(i)) = table(grid,wind,omega,error,ref,beta,rate,tower, ...
        'VariableNames',{'time_s','wind_m_s','omega_rad_s','error_rad_s', ...
        'command_deg','pitch_deg','rate_deg_s','tower_m'});
    keep = grid >= start;
    values(i,:) = [sqrt(mean(error(keep).^2)), trapz(grid(keep),abs(rate(keep))), ...
        max(abs(rate(keep))), max(abs(tower(keep)))];
end
metrics = [table(design), array2table(values,'VariableNames', ...
    {'rms_error_rad_s','pitch_travel_deg','peak_rate_deg_s','peak_tower_m'})];
end

function out = simulate_design(model,parameters,stop)
% Supply variables for this run only. Leave already open models untouched.
if ~bdIsLoaded(model)
    load_system(model);
    cleanup = onCleanup(@() close_system(model,0));
end
in = Simulink.SimulationInput(model);
names = fieldnames(parameters);
for k = 1:numel(names)
    name = names{k};
    in = in.setVariable(name,parameters.(name));
end
in = in.setModelParameter('StopTime',num2str(stop));
out = sim(in);
end

function values = align_signal(signal,grid)
% Every To Workspace block saves its own timestamps as a timeseries.
[t,indices] = unique(signal.Time(:),'stable');
y = signal.Data(:);
assert(t(1) <= grid(1) && t(end) >= grid(end),'Incomplete signal');
values = interp1(t,y(indices),grid,'linear');
assert(all(isfinite(values)),'Nonfinite signal');
end
