s = tf('s');

%% 1) Driftspunkt
v0     = 17.24;             % [m/s]
beta0  = 19.38;             % [deg]
Omega0 = 1.2671090446113;   % [rad/s]

%% 2) Pitchaktuator
tau_beta     = 0.1;         % [s]
beta_dot_max = 8;           % [deg/s]
beta_min     = 0;           % [deg]
beta_max     = 90;          % [deg]

%% 3) Lineær model
% Omega(s) / beta(s)
G_tower = tf([-0.04535 0.00211 -0.1879], ...
             [1 10.23 6.457 41.79 1.954]);


%% 4) Positiv ækvivalent plante til regulator-design
% Planten er negativ, fordi større pitch giver lavere rotorhastighed.
% Til PI-design bruger vi derfor den positive ækvivalente plante.
Gp = -G_tower;

%% 5) Valg af designparametre
% Det eneste der vælges her:
Ni = 2;                     % PI-parameter
gammaM_target = 60;         % [deg] ønsket fase-margin

%% 6) Beregn wc ud fra fasebalanceligningen
% PI-leddets fasebidrag ved crossover-frekvensen:
phi_PI = -atan(1/Ni) * 180/pi;   % [deg]

% Plantens fase skal være:
% angle(Gp(j*wc)) + phi_PI = -180 + gammaM_target
% <=> angle(Gp(j*wc)) - targetPhaseGp = 0
targetPhaseGp = -180 + gammaM_target - phi_PI;   % [deg]

% Funktion til phasesfejl
phase_error = @(w) phase_deg(Gp, w) - targetPhaseGp;

% Søg efter fortegnsskift i et bredt frekvensinterval
w_grid = logspace(-4, 3, 5000);     % [rad/s]
err_grid = arrayfun(phase_error, w_grid);

idx = find(err_grid(1:end-1).*err_grid(2:end) <= 0, 1, 'first');

if isempty(idx)
    error('Ingen gyldig wc fundet. Prøv en anden kombination af Ni og gammaM_target.');
end

% Numerisk løsning for wc
wc = fzero(phase_error, [w_grid(idx), w_grid(idx+1)]);

%% 7) Beregn PI-parametre
% Ti findes direkte fra LCD1-reglen
Ti = Ni / wc;

% Beregn |Gp(j*wc)|
magGp = abs(squeeze(freqresp(Gp, wc)));

% PI-delens magnitude uden Kp:
% |C_PI(j*wc)| = Kp * sqrt(1 + (wc*Ti)^2) / (wc*Ti)
Cpi_factor = sqrt(1 + (wc*Ti)^2) / (wc*Ti);

% Krav ved crossover: |C_PI(j*wc)*Gp(j*wc)| = 1
Kp = 1 / (Cpi_factor * magGp);
Ki = Kp / Ti;

% PI-regulator
C = Kp + Ki/s;

%% 8) Open loop og marginer
L = minreal(C * Gp);

[GM, PM, Wcg, Wcp] = margin(L);

%% 9) Closed loop
% Da vi bruger Gp = -G, kan vi bruge standard negativ feedback
T = minreal(feedback(L, 1));
pole(T)
isstable(T)
info = stepinfo(T);

%% 10) Udskriv resultater
disp('--------------------------------------------')
disp('PI-design for pitchregulering')
disp('--------------------------------------------')

fprintf('Driftspunkt:\n');
fprintf('  v0     = %.6f m/s\n', v0);
fprintf('  beta0  = %.6f deg\n', beta0);
fprintf('  Omega0 = %.12f rad/s\n\n', Omega0);

fprintf('Valgte designparametre:\n');
fprintf('  Ni             = %.6f\n', Ni);
fprintf('  gammaM target  = %.6f deg\n', gammaM_target);
fprintf('  phi_PI         = %.12f deg\n', phi_PI);
fprintf('  target phase G = %.12f deg\n\n', targetPhaseGp);

fprintf('Beregnet crossover-frekvens:\n');
fprintf('  wc = %.12f rad/s\n\n', wc);

fprintf('Beregnet PI:\n');
fprintf('  Ti = %.12f s\n', Ti);
fprintf('  Kp = %.12f\n', Kp);
fprintf('  Ki = %.12f\n\n', Ki);

fprintf('Open loop marginer:\n');
fprintf('  Fase-margin = %.12f deg\n', PM);
fprintf('  Crossover   = %.12f rad/s\n\n', Wcp);

fprintf('Closed loop stepinfo:\n');
fprintf('  RiseTime     = %.12f s\n', info.RiseTime);
fprintf('  SettlingTime = %.12f s\n', info.SettlingTime);
fprintf('  Overshoot    = %.12f %%\n', info.Overshoot);

disp('--------------------------------------------')

%% 11) Plot
figure;
margin(L);
grid on;
title('Open loop Bodeplot med PI-regulator');

figure;
step(T);
grid on;
title('Closed loop steprespons');

%% Lokal funktion
function ph = phase_deg(sys, w)
    % Returnerer fasen af systemet i grader ved frekvensen w [rad/s]
    resp = squeeze(freqresp(sys, w));
    ph = angle(resp) * 180/pi;
end
