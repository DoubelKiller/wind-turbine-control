function p = plant_parameters()
%PLANT_PARAMETERS Parameter and lookup-table calculations from param.m.
% Export just the variables read by the two closed-loop models.

%% Parameters
rho   = 1.225;          % kg/m^3
R     = 63;             % m
A     = 12445.3;        % m^2
Ngear = 97;             % -

Omega0_rpm = 12.1;
Omega0     = Omega0_rpm*2*pi/60;     % rad/s

% Stable Region-3 operating point for current Cp-table
beta0_deg = 19.38;      % deg
v0        = 17.24;      % m/s

Jeq = 4.3858391e7;

%% Cp table
v_eps      = 0.1;
Omega_eps  = 0.1;

beta_vec   = (0:0.5:90)';
lambda_vec = 0.1:0.1:15.0;

Cp_table = zeros(length(beta_vec), length(lambda_vec));

for i = 1:length(beta_vec)
    beta = beta_vec(i);

    for j = 1:length(lambda_vec)
        lambda = lambda_vec(j);

        inv_lambdai = 1/(lambda + 0.08*beta) - 0.035/(beta^3 + 1);

        if inv_lambdai <= 0 || ~isfinite(inv_lambdai)
            Cp = 0;
        else
            lambdai = 1 / inv_lambdai;
            Cp = 0.5176 * (116/lambdai - 0.4*beta - 5) * exp(-21/lambdai) + 0.0068*lambda;
        end

        if ~isfinite(Cp) || Cp < 0
            Cp = 0;
        end

        Cp_table(i,j) = Cp;
    end
end

Cp_table = min(max(Cp_table, 0), 0.5);

%% Check chosen operating point
Omega_safe = max(abs(Omega0), Omega_eps);
v_safe     = max(v0, v_eps);

lambda0 = Omega_safe * R / v_safe;
lambda0 = min(max(lambda0, min(lambda_vec)), max(lambda_vec));

beta0_clip = min(max(beta0_deg, min(beta_vec)), max(beta_vec));

Cp0 = interp2(lambda_vec, beta_vec, Cp_table, lambda0, beta0_clip, 'linear', 0);
%% Tower fore-aft dynamics


m_tower   = 347460;      % [kg]
m_nacelle = 240000;      % [kg]
m_rotor   = 110000;      % [kg]

m_Teff = m_nacelle + m_rotor + 0.25*m_tower;

f_T = 0.3240;              % [Hz]
omega_T = 2*pi*f_T;      % [rad/s]
zeta_T = 0.01;           % [-]

k_T = m_Teff*omega_T^2;
d_T = 2*zeta_T*m_Teff*omega_T;

%% Approximate CT model for tower thrust
CT0 = 0.29;              % thrust coefficient at operating point
CT_min = 0.02;           % lower limit for CT
CT_max = 1.20;           % upper limit for CT

CT_gain = CT0 / max(Cp0, 1e-6);

% The comparison script sets the initial speed to the precise reference
% used by the Constant block after computing the lookup-table scale.
Omega0 = 1.2671088796199;
p = struct('A', A, 'Ngear', Ngear, 'Jeq', Jeq, 'Omega0', Omega0, ...
    'beta_vec', beta_vec, 'lambda_vec', lambda_vec, 'Cp_table', Cp_table, ...
    'CT_min', CT_min, 'CT_max', CT_max, 'CT_gain', CT_gain, ...
    'm_Teff', m_Teff, 'd_T', d_T, 'k_T', k_T);
end
