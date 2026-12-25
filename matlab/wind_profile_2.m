function [t, v_m2] = wind_profile_2(seed)
% Adapted from vindmodel2.m. Keep the numerical generator and restore
% the caller's random stream. No figures or workspace files are created.
if nargin < 1
    seed = 7;
end
previous = rng;
restore = onCleanup(@() rng(previous));

Ts   = 0.05;              % sample time [s]
Tend = 900;               % simuleringstid [s]
t    = (0:Ts:Tend)';      % tidsvektor
N    = numel(t);

% Region 3 grænser
v_min = 11.40;            % [m/s]
v_max = 25.00;            % [m/s]

% Arbejdspunkt
v0         = 17.24;       % [m/s]
t_hold = 30;              % [s]

% Turbulens fade-in
turb_fade_time = 50;      % [s]

% Turbulensniveau
% Lavere end før, så signalet ikke bliver for hårdt for Simulink-test
sigma_turb_M2 = 0.35;     % [m/s]

v_low_target  = 14.90;    % [m/s] lav Region 3 vind
v_high_target = 23.30;    % [m/s] høj Region 3 vind
v_end_target  = v0;       % [m/s] tilbage til arbejdspunktet

A_down = v_low_target  - v0;
A_up   = v_high_target - v_low_target;
A_back = v_end_target  - v_high_target;

vm_m2 = v0*ones(N,1);

% Først roligt ned mod lav Region 3 vind
vm_m2 = vm_m2 + smoothRamp(t, 100, 280, A_down);

% Lille ophold omkring lav vind, men uden at middelvinden bliver helt flad
vm_m2 = vm_m2 + smoothRamp(t, 280, 360, +0.35);
vm_m2 = vm_m2 + smoothRamp(t, 360, 440, -0.35);

% Små glatte variationer omkring lav vind
vm_m2 = vm_m2 + oneCosGust(t, 310, 80, +0.30);
vm_m2 = vm_m2 - oneCosGust(t, 380, 70, +0.25);

% Derefter langsomt op mod høj Region 3 vind
vm_m2 = vm_m2 + smoothRamp(t, 440, 680, A_up);

% Høj vind-del: små variationer, så signalet ikke bliver helt fladt
vm_m2 = vm_m2 + smoothRamp(t, 680, 740, +0.25);
vm_m2 = vm_m2 + smoothRamp(t, 740, 800, -0.25);

% Små vindstød i høj vind, men ikke så store at signalet rammer 25 m/s
vm_m2 = vm_m2 + oneCosGust(t, 710, 70, +0.20);
vm_m2 = vm_m2 - oneCosGust(t, 790, 60, +0.15);

% Til sidst tilbage mod arbejdspunktet
vm_m2 = vm_m2 + smoothRamp(t, 800, 890, A_back);

% Langsom naturlig variation ovenpå middelvinden
slow_m2 = 0.22*sin(2*pi*(t - t_hold)/260 + 0.4) + ...
          0.13*sin(2*pi*(t - t_hold)/105 + 1.1) + ...
          0.06*sin(2*pi*(t - t_hold)/55  + 0.7);

fade_m2 = smoothFade(t, t_hold, 150);
vm_m2 = vm_m2 + fade_m2.*slow_m2;

% Start præcis i arbejdspunktet
vm_m2(t < t_hold) = v0;

% Hold middelvinden væk fra Region 3 grænserne før turbulens
vm_m2 = softLimit(vm_m2, v_min + 0.90, v_max - 0.90);

% Turbulens
rng(seed, 'twister');
vt_m2 = makeHenriksenTurbulence(t, Ts, vm_m2, sigma_turb_M2, t_hold, turb_fade_time);

% Samlet vindsignal
v_m2 = vm_m2 + vt_m2;
v_m2(t < t_hold) = v0;

% Endeligt signal holdes i Region 3 med lidt margin
v_m2 = softLimit(v_m2, v_min + 0.25, v_max - 0.25);
end

function y = smoothRamp(t,t1,t2,A)
% Glat ramp fra 0 til A med cubic smoothstep.

    y = zeros(size(t));

    idx = (t >= t1) & (t <= t2);
    tau = (t(idx)-t1)/(t2-t1);

    s = 3*tau.^2 - 2*tau.^3;

    y(idx) = A*s;
    y(t > t2) = A;
end

function y = smoothFade(t,t1,t2)
% Glat overgang fra 0 til 1.

    y = zeros(size(t));

    idx = (t >= t1) & (t <= t2);
    tau = (t(idx)-t1)/(t2-t1);

    s = 3*tau.^2 - 2*tau.^3;

    y(idx) = s;
    y(t > t2) = 1;
end

function g = oneCosGust(t,t_start,duration,A)
% Glat 1-cos vindstød med amplitude A.

    g = zeros(size(t));

    idx = (t >= t_start) & (t <= t_start + duration);
    tau = (t(idx)-t_start)/duration;

    g(idx) = 0.5*A*(1 - cos(2*pi*tau));
end

function v = softLimit(v, lower, upper)
% Begrænser signalet til Region 3 intervallet med margin.

    v = min(max(v, lower), upper);
end

function vt = makeHenriksenTurbulence(t, Ts, vm, sigma_target, t_hold, fade_time)
% Henriksen-lignende turbulensmodel:
%
%   v = vm + vt
%   vt(s) = k(vm) / ((p1(vm)*s + 1)*(p2(vm)*s + 1)) * e
%
% Turbulensen skaleres til sigma_target.

    N = numel(t);
    e = randn(N,1);

    vt_raw = zeros(N,1);

    x1 = 0;      % x1 = vt
    x2 = 0;      % x2 = dvt/dt

    for i = 2:N

        vm_i = vm(i);

        p1 = wind_p1(vm_i);
        p2 = wind_p2(vm_i);
        k  = wind_k(vm_i);

        dx1 = x2;
        dx2 = -(1/(p1*p2))*x1 ...
              - ((p1+p2)/(p1*p2))*x2 ...
              + (k/(p1*p2))*e(i);

        x1 = x1 + Ts*dx1;
        x2 = x2 + Ts*dx2;

        vt_raw(i) = x1;
    end

    % Fjern langsom numerisk drift
    window = round(80/Ts);
    vt_raw = vt_raw - movmean(vt_raw, window, 'Endpoints','shrink');

    % Skaler turbulens
    idx_scale = t > (t_hold + fade_time);
    raw_std = std(vt_raw(idx_scale));

    if raw_std < 1e-9
        raw_std = 1;
    end

    vt = vt_raw/raw_std*sigma_target;

    % Begræns ekstreme tilfældige spikes
    vt_limit = 0.80;
    vt = min(max(vt, -vt_limit), vt_limit);

    % Fade-in i starten
    fade = smoothFade(t, t_hold, t_hold + fade_time);
    vt = vt.*fade;
    vt(t < t_hold) = 0;
end

function p1 = wind_p1(vm)
% Approksimation af p1-kurven fra Henriksen Fig. 2.2.

    vm = min(max(vm,5),30);
    p1 = 25 + 115*exp(-0.13*(vm - 5));
end

function p2 = wind_p2(vm)
% Approksimation af p2-kurven fra Henriksen Fig. 2.2.

    vm = min(max(vm,5),30);
    p2 = 1 + 3*exp(-0.12*(vm - 5));
end

function k = wind_k(vm)
% Approksimation af k-kurven fra Henriksen Fig. 2.2.

    vm = min(max(vm,5),30);
    k = 5 + 8*((vm - 5)/(30 - 5))^0.75;
end
