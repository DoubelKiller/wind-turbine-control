function [t, v] = wind_profile_1(seed)
% Adapted from region3_wind.m. Keep the numerical generator and restore
% the caller's random stream. No figures or workspace files are created.
if nargin < 1
    seed = 7;
end
previous = rng;
restore = onCleanup(@() rng(previous));

Ts   = 0.05;              % sample time [s]
Tend = 700;               % simuleringstid [s]
t    = (0:Ts:Tend)';      % tidsvektor
N    = length(t);

% Region 3 grænser
v_min = 11.40;            % [m/s]
v_max = 25.00;            % [m/s]

% Mit driftpunkt
v0        = 17.24;        % [m/s]
t_hold = 25;              % [s]

% Turbulensen fades langsomt ind
turb_fade_time = 40;      % [s]

% Turbulensniveau. Man kan skrue lidt op/ned her.
% 0.06 = rolig vind, 0.08 = normal, 0.10-0.12 = hårdere test
TI = 0.08;

rng(seed, 'twister');                   % samme vind hver gang

%% 2. Middelvind vm(t)

vm = v0*ones(N,1);

% Glatte ændringer i middelvinden
vm = vm + smoothRamp(t,  80, 140, +1.00);
vm = vm + smoothRamp(t, 180, 260, -1.30);
vm = vm + smoothRamp(t, 320, 400, +2.10);
vm = vm + smoothRamp(t, 500, 560, -2.60);
vm = vm + smoothRamp(t, 610, 660, +1.80);

% Små langsomme variationer, så vinden ikke ser helt kunstig ud
slow_var = 0.25*sin(2*pi*(t - t_hold)/230) + ...
           0.15*sin(2*pi*(t - t_hold)/95);

slow_fade = smoothFade(t, t_hold, 80);
vm = vm + slow_fade.*slow_var;

% Nogle glatte vindstød
vm = vm + oneCosGust(t, 260, 50, +1.00);
vm = vm - oneCosGust(t, 460, 45, +0.80);
vm = vm + oneCosGust(t, 590, 60, +2.00);

% I starten holder jeg vinden præcis ved driftpunktet
vm(t < t_hold) = v0;

% Jeg holder lidt afstand til grænserne, før turbulensen lægges på
vm = min(max(vm, v_min + 0.8), v_max - 1.0);

%% 3. Turbulens vt(t)

% I Henriksen bruges en filtreret støjmodel:
%
%   vt(s) = k(vm) / ((p1(vm)*s + 1)*(p2(vm)*s + 1)) * e
%

e = randn(N,1);

vt_raw = zeros(N,1);

% Tilstandsvariable for filteret
x1 = 0;      % x1 svarer til vt
x2 = 0;      % x2 svarer til dvt/dt

for i = 2:N

    vm_i = vm(i);

    p1 = wind_p1(vm_i);
    p2 = wind_p2(vm_i);
    k  = wind_k(vm_i);

    % Tilstandsform af 2. ordens filteret
    dx1 = x2;
    dx2 = -(1/(p1*p2))*x1 - ((p1+p2)/(p1*p2))*x2 + (k/(p1*p2))*e(i);

    % Simpel Euler integration
    x1 = x1 + Ts*dx1;
    x2 = x2 + Ts*dx2;

    vt_raw(i) = x1;
end

% Fjerner langsom drift fra støjsignalet
window = round(80/Ts);
vt_raw = vt_raw - movmean(vt_raw, window, 'Endpoints', 'shrink');

% Skalerer turbulensen til et passende niveau
idx_scale = t > (t_hold + turb_fade_time);
raw_std = std(vt_raw(idx_scale));

if raw_std < 1e-9
    raw_std = 1;
end

sigma_target = TI*v0;
vt = vt_raw/raw_std*sigma_target;

% Lidt større turbulens ved større middelvind
vt = vt.*(vm/v0);

% Begrænser enkelte meget store støjspidser
vt_limit = 2.0;
vt = min(max(vt, -vt_limit), vt_limit);

% Fader turbulensen langsomt ind
turb_fade = smoothFade(t, t_hold, t_hold + turb_fade_time);
vt = vt.*turb_fade;
vt(t < t_hold) = 0;

%% 4. Samlet vindsignal

v = vm + vt;

% Sørger for, at vinden altid er i Region 3
v = min(max(v, v_min), v_max);

% Første sekunder er stadig præcis driftpunktet
v(t < t_hold) = v0;
end

function y = smoothRamp(t,t1,t2,A)
% Glat ramp fra 0 til A

    y = zeros(size(t));
    idx = (t >= t1) & (t <= t2);
    tau = (t(idx)-t1)/(t2-t1);

    s = 3*tau.^2 - 2*tau.^3;

    y(idx) = A*s;
    y(t > t2) = A;
end

function y = smoothFade(t,t1,t2)
% Glat overgang fra 0 til 1

    y = zeros(size(t));
    idx = (t >= t1) & (t <= t2);
    tau = (t(idx)-t1)/(t2-t1);

    s = 3*tau.^2 - 2*tau.^3;

    y(idx) = s;
    y(t > t2) = 1;
end

function g = oneCosGust(t,t_start,duration,A)
% Simpelt 1-cos vindstød

    g = zeros(size(t));
    idx = (t >= t_start) & (t <= t_start + duration);
    tau = (t(idx)-t_start)/duration;

    g(idx) = 0.5*A*(1 - cos(2*pi*tau));
end

function p1 = wind_p1(vm)
% Approksimation af p1-kurven fra Henriksen Fig. 2.2

    vm = min(max(vm,5),30);
    p1 = 25 + 115*exp(-0.13*(vm - 5));
end

function p2 = wind_p2(vm)
% Approksimation af p2-kurven fra Henriksen Fig. 2.2

    vm = min(max(vm,5),30);
    p2 = 1 + 3*exp(-0.12*(vm - 5));
end

function k = wind_k(vm)
% Approksimation af k-kurven fra Henriksen Fig. 2.2

    vm = min(max(vm,5),30);
    k = 5 + 8*((vm - 5)/(30 - 5))^0.75;
end
