%% =========================================================
% PI-SØGNING FOR MODEL MED TÅRNDYNAMIK
%
% Formål:
%   - bruge den nye lineære transfer function med tårndynamik
%   - finde en god PI-regulator ved direkte søgning på Kp og Ki
%   - kontrollere stabilitet, fasemargin, rise time, settling time,
%     overshoot og regulatoraktivitet
%
% VIGTIGT:
% Den gamle koefficienttilpasning med a2, a1 og b bruges IKKE her,
% fordi den kun gælder for den gamle 2.-ordens model.
%% =========================================================


s = tf('s');

if ~exist('files','dir')
    mkdir('files');
end

%% =========================================================
% 1) LINEÆR MODEL MED TÅRNDYNAMIK
%% =========================================================

% Faktisk anlæg: Delta beta_ref [deg] -> Delta omega [rad/s]
% Denne transfer function kommer fra linearisering af modellen med tårndynamik.
G = tf([-0.04535 0.00211 -0.1879], ...
       [1 10.23 6.457 41.79 1.954]);

% Positiv ækvivalent plante til standard negativ feedback.
% G er negativ, fordi større pitch giver lavere rotorhastighed.
Gp = -G;

% Tårnets egenfrekvens
f_T = 0.3240;                 % [Hz]
omega_T = 2*pi*f_T;           % [rad/s]

fprintf('\n============================================\n');
fprintf('LINEÆR MODEL MED TÅRNDYNAMIK\n');
fprintf('============================================\n');
G
fprintf('DC-gain for G  = %.6f rad/s per deg\n', dcgain(G));
fprintf('DC-gain for Gp = %.6f rad/s per deg\n', dcgain(Gp));
fprintf('Tårnfrekvens omega_T = %.4f rad/s\n', omega_T);
fprintf('============================================\n\n');

%% =========================================================
% 2) OPTIONAL FORSTYRRELSESKANAL
%% =========================================================
% Hvis du har en ny linearization fra vind til omega, kan du indsætte den her.
% Hvis ikke, lad Gv = [].
%
% Eksempel:
% Gv = tf([num1 num2 ...], [den1 den2 ...]);

Gv = [];

use_wind_disturbance = ~isempty(Gv);

%% =========================================================
% 3) SØGEGITTER FOR PI
%% =========================================================
% Her søges direkte på Kp og Ki.
% Områderne kan justeres, hvis du vil søge bredere.

Kp_vec = linspace(5, 450, 220);
Ki_vec = linspace(0.5, 140, 220);

%% =========================================================
% 4) INGENIØRMÆSSIGE KRAV / MÅL
%% =========================================================

PM_min_deg       = 50;      % minimum acceptabel fasemargin
PM_target_deg    = 60;      % ønsket fasemargin
OS_target_pct    = 15;      % ønsket overshoot [%]
ST_target_s      = 10;      % ønsket settling time [s]
RT_target_s      = 2;       % ønsket rise time [s]
peakU_target_deg = 8.0;     % ønsket maks. |Delta beta_ref| [deg]

% Ekstra penalty hvis krydsfrekvens kommer tæt på tårnfrekvensen
% fordi regulatoren helst ikke skal arbejde for tæt på tårnets resonans.
Wcp_target_max = 0.8*omega_T;  % ca. 80% af tårnfrekvens

% Hvis Gv bruges
peakDv_target_p02 = 0.010;     % for +0.2 m/s
peakDv_target_m02 = 0.010;     % for -0.2 m/s
peakDv_target_m05 = 0.020;     % for -0.5 m/s

%% =========================================================
% 5) TESTSIGNALER I TIDSOMRÅDET
%% =========================================================

t = 0:0.05:140;
t_step = 10;

% Referencespring i rotorhastighed
domega_ref = zeros(size(t));
domega_ref(t >= t_step) = 0.01;   % [rad/s]

% Vindstep, kun hvis Gv er indsat
dv_list = [0.2, -0.2, -0.5];
dv_signals = cell(size(dv_list));

for k = 1:numel(dv_list)
    dv = zeros(size(t));
    dv(t >= t_step) = dv_list(k);
    dv_signals{k} = dv;
end

% Åben sløjfe for vindforstyrrelser
if use_wind_disturbance
    domega_v_ol = cell(size(dv_list));
    peakDv_ol   = zeros(size(dv_list));

    for k = 1:numel(dv_list)
        domega_v_ol{k} = lsim(Gv, dv_signals{k}, t);
        peakDv_ol(k)   = max(abs(domega_v_ol{k}));
    end
else
    domega_v_ol = {};
    peakDv_ol   = [];
end

%% =========================================================
% 6) SØGNING EFTER PI-KANDIDATER
%% =========================================================

results = struct([]);
idx = 0;

for iKp = 1:numel(Kp_vec)
    for iKi = 1:numel(Ki_vec)

        Kp = Kp_vec(iKp);
        Ki = Ki_vec(iKi);

        C = Kp + Ki/s;
        L = minreal(C*Gp);

        % Lukket sløjfe fra reference til rotorhastighed
        Tref = minreal(feedback(L, 1));

        if ~isstable(Tref)
            continue;
        end

        % Regulatoroutput fra referencesignal til Delta beta_ref
        Uref = minreal(C/(1 + L));

        % Stabilitetsmarginer
        [GM, PM, Wcg, Wcp] = margin(L);

        if isnan(PM) || PM < PM_min_deg
            continue;
        end

        if isempty(Wcp) || isnan(Wcp) || Wcp <= 0
            continue;
        end

        if isempty(GM) || isnan(GM)
            GM_dB = NaN;
        elseif isinf(GM)
            GM_dB = Inf;
        else
            GM_dB = 20*log10(GM);
        end

        % Stepinfo
        info = stepinfo(Tref);

        if isnan(info.SettlingTime) || isinf(info.SettlingTime)
            continue;
        end

        if isnan(info.RiseTime) || isinf(info.RiseTime)
            continue;
        end

        % Referencespring response
        y_ref = lsim(Tref, domega_ref, t);
        u_ref = lsim(Uref, domega_ref, t);

        e_ref   = domega_ref(:) - y_ref(:);
        IAE_ref = trapz(t(:), abs(e_ref));
        peakU   = max(abs(u_ref(:)));

        % Wind disturbance response, hvis Gv findes
        if use_wind_disturbance
            Tvd_cl = minreal(Gv/(1 + L));

            yv_p02 = lsim(Tvd_cl, dv_signals{1}, t);
            yv_m02 = lsim(Tvd_cl, dv_signals{2}, t);
            yv_m05 = lsim(Tvd_cl, dv_signals{3}, t);

            peakDv_p02 = max(abs(yv_p02(:)));
            peakDv_m02 = max(abs(yv_m02(:)));
            peakDv_m05 = max(abs(yv_m05(:)));

            IAE_v_p02 = trapz(t(:), abs(yv_p02(:)));
            IAE_v_m02 = trapz(t(:), abs(yv_m02(:)));
            IAE_v_m05 = trapz(t(:), abs(yv_m05(:)));

            improve_p02 = peakDv_p02 / peakDv_ol(1);
            improve_m02 = peakDv_m02 / peakDv_ol(2);
            improve_m05 = peakDv_m05 / peakDv_ol(3);
        else
            peakDv_p02 = NaN;
            peakDv_m02 = NaN;
            peakDv_m05 = NaN;

            IAE_v_p02 = NaN;
            IAE_v_m02 = NaN;
            IAE_v_m05 = NaN;

            improve_p02 = NaN;
            improve_m02 = NaN;
            improve_m05 = NaN;
        end

        %% =================================================
        % 7) COST FUNCTION
        %% =================================================

        pen_PM = max(0, (PM_target_deg - PM)/PM_target_deg).^2;

        % Penalty hvis crossover ligger for tæt på tårnfrekvensen
        pen_Wcp = max(0, (Wcp - Wcp_target_max)/Wcp_target_max).^2;

        % Grund-cost uden vindforstyrrelse
        J = ...
            3.0*(info.Overshoot / OS_target_pct).^2 + ...
            2.5*(info.SettlingTime / ST_target_s).^2 + ...
            1.5*(info.RiseTime / RT_target_s).^2 + ...
            2.0*(peakU / peakU_target_deg).^2 + ...
            1.0*(IAE_ref / 0.1).^2 + ...
            3.0*pen_PM + ...
            3.0*pen_Wcp;

        % Ekstra cost hvis Gv er indsat
        if use_wind_disturbance
            J = J + ...
                2.0*(peakDv_p02 / peakDv_target_p02).^2 + ...
                2.0*(peakDv_m02 / peakDv_target_m02).^2 + ...
                3.5*(peakDv_m05 / peakDv_target_m05).^2 + ...
                0.8*(IAE_v_p02 / 0.2).^2 + ...
                0.8*(IAE_v_m02 / 0.2).^2 + ...
                1.2*(IAE_v_m05 / 0.4).^2;
        end

        %% =================================================
        % 8) GEM RESULTAT
        %% =================================================

        idx = idx + 1;

        results(idx).Kp = Kp;
        results(idx).Ki = Ki;

        results(idx).OS_pct = info.Overshoot;
        results(idx).ST_s   = info.SettlingTime;
        results(idx).RiseTime_s = info.RiseTime;
        results(idx).PeakTime_s = info.PeakTime;

        results(idx).PM_deg = PM;
        results(idx).GM_dB  = GM_dB;
        results(idx).Wcp    = Wcp;

        results(idx).peakU_deg = peakU;
        results(idx).IAE_ref   = IAE_ref;

        results(idx).peakDv_p02 = peakDv_p02;
        results(idx).peakDv_m02 = peakDv_m02;
        results(idx).peakDv_m05 = peakDv_m05;

        results(idx).IAE_v_p02 = IAE_v_p02;
        results(idx).IAE_v_m02 = IAE_v_m02;
        results(idx).IAE_v_m05 = IAE_v_m05;

        results(idx).improve_p02 = improve_p02;
        results(idx).improve_m02 = improve_m02;
        results(idx).improve_m05 = improve_m05;

        results(idx).J = J;
    end
end

if isempty(results)
    error('Ingen mulige PI-kandidater blev fundet. Udvid Kp/Ki-området eller lemp kravene.');
end

%% =========================================================
% 9) SORTÉR RESULTATER
%% =========================================================

T = struct2table(results);
T = sortrows(T, 'J', 'ascend');

fprintf('\n=========================================================\n');
fprintf('TOP 15 PI-KANDIDATER MED TÅRNDYNAMIK\n');
fprintf('=========================================================\n');

disp(T(1:min(15,height(T)), ...
    {'Kp','Ki','OS_pct','ST_s','RiseTime_s','PM_deg','Wcp','peakU_deg','J'}));

best = T(1,:);

fprintf('\n================ BEDSTE KANDIDAT ================\n');
fprintf('Kp     = %.6f\n', best.Kp);
fprintf('Ki     = %.6f\n', best.Ki);
fprintf('OS     = %.2f %%\n', best.OS_pct);
fprintf('ST     = %.2f s\n', best.ST_s);
fprintf('Rise   = %.2f s\n', best.RiseTime_s);
fprintf('PM     = %.2f deg\n', best.PM_deg);
fprintf('Wcp    = %.4f rad/s\n', best.Wcp);
fprintf('Peak |Delta beta_ref| = %.4f deg\n', best.peakU_deg);

if use_wind_disturbance
    fprintf('Peak |Delta omega| for dv=+0.2  = %.5f rad/s\n', best.peakDv_p02);
    fprintf('Peak |Delta omega| for dv=-0.2  = %.5f rad/s\n', best.peakDv_m02);
    fprintf('Peak |Delta omega| for dv=-0.5  = %.5f rad/s\n', best.peakDv_m05);
end

fprintf('Cost J = %.4f\n', best.J);
fprintf('=================================================\n');

%% =========================================================
% 10) GENOPBYG BEDSTE REGULATOR
%% =========================================================

Kp_best = best.Kp;
Ki_best = best.Ki;

C_best = Kp_best + Ki_best/s;
L_best = minreal(C_best*Gp);

Tref_best = minreal(feedback(L_best,1));
Uref_best = minreal(C_best/(1 + L_best));

if use_wind_disturbance
    Tvd_best = minreal(Gv/(1 + L_best));
end

y_ref_best = lsim(Tref_best, domega_ref, t);
u_ref_best = lsim(Uref_best, domega_ref, t);

%% =========================================================
% 11) PLOTS FOR BEDSTE KANDIDAT
%% =========================================================

% Reference response
fig1 = figure('Color','w','Position',[100 100 900 450]);
plot(t, domega_ref, 'LineWidth',1.5); hold on;
plot(t, y_ref_best, 'LineWidth',1.8);
grid on;
xlabel('Tid [s]');
ylabel('\Delta\omega [rad/s]');
title(sprintf('Bedste PI med tårndynamik: referencespring (Kp=%.2f, Ki=%.2f)', ...
    Kp_best, Ki_best));
legend('\Delta\omega_{ref}', '\Delta\omega', 'Location','best');
xlim([0 140]);
exportgraphics(fig1, 'files/best_pi_tower_reference_response.png', 'Resolution', 300);

% Closed-loop step response
info_step = stepinfo(Tref_best);
t_end_step = max(30, 5*info_step.SettlingTime);

fig2 = figure('Color','w','Position',[150 150 900 450]);
step(Tref_best, 0:0.01:t_end_step);
grid on;
xlabel('Tid [s]');
ylabel('Amplitude');
title('Closed-loop steprespons for bedste PI med tårndynamik');
ylim([0 1.3]);
xlim([0 t_end_step]);
yline(1,'k:');
exportgraphics(fig2, 'files/best_pi_tower_closed_loop_step.png', 'Resolution', 300);

% Regulator output
fig3 = figure('Color','w','Position',[200 200 900 450]);
plot(t, u_ref_best, 'LineWidth',1.8);
grid on;
xlabel('Tid [s]');
ylabel('\Delta\beta_{ref} [deg]');
title('Bedste PI med tårndynamik: regulatoroutput');
xlim([0 140]);
exportgraphics(fig3, 'files/best_pi_tower_regulator_output.png', 'Resolution', 300);

% Bode / margin
fig4 = figure('Color','w','Position',[250 250 900 650]);
margin(L_best);
grid on;
title('Stabilitetsmarginer for bedste PI med tårndynamik');
exportgraphics(fig4, 'files/best_pi_tower_margin.png', 'Resolution', 300);

% Candidates plot
fig5 = figure('Color','w','Position',[300 300 850 550]);
scatter(T.ST_s, T.OS_pct, 45, T.J, 'filled');
grid on;
colorbar;
xlabel('Settling time [s]');
ylabel('Overshoot [%]');
title('PI-kandidater med tårndynamik: settling time vs. overshoot');
exportgraphics(fig5, 'files/pi_candidates_tower_settling_overshoot.png', 'Resolution', 300);

%% =========================================================
% 12) WIND DISTURBANCE PLOTS, HVIS Gv FINDES
%% =========================================================

if use_wind_disturbance

    yv_p02_best = lsim(Tvd_best, dv_signals{1}, t);
    yv_m02_best = lsim(Tvd_best, dv_signals{2}, t);
    yv_m05_best = lsim(Tvd_best, dv_signals{3}, t);

    fig6 = figure('Color','w','Position',[100 100 900 450]);
    plot(t, domega_v_ol{1}, 'LineWidth',1.6); hold on;
    plot(t, yv_p02_best, 'LineWidth',1.6);
    grid on;
    xlabel('Tid [s]');
    ylabel('\Delta\omega [rad/s]');
    title('Undertrykkelse af vindforstyrrelse, \Delta v = +0.2 m/s');
    legend('Åben sløjfe','Lukket sløjfe','Location','best');
    xlim([0 140]);
    exportgraphics(fig6, 'files/best_pi_tower_wind_plus02.png', 'Resolution', 300);

    fig7 = figure('Color','w','Position',[150 150 900 450]);
    plot(t, domega_v_ol{2}, 'LineWidth',1.6); hold on;
    plot(t, yv_m02_best, 'LineWidth',1.6);
    grid on;
    xlabel('Tid [s]');
    ylabel('\Delta\omega [rad/s]');
    title('Undertrykkelse af vindforstyrrelse, \Delta v = -0.2 m/s');
    legend('Åben sløjfe','Lukket sløjfe','Location','best');
    xlim([0 140]);
    exportgraphics(fig7, 'files/best_pi_tower_wind_minus02.png', 'Resolution', 300);

    fig8 = figure('Color','w','Position',[200 200 900 450]);
    plot(t, domega_v_ol{3}, 'LineWidth',1.6); hold on;
    plot(t, yv_m05_best, 'LineWidth',1.6);
    grid on;
    xlabel('Tid [s]');
    ylabel('\Delta\omega [rad/s]');
    title('Undertrykkelse af vindforstyrrelse, \Delta v = -0.5 m/s');
    legend('Åben sløjfe','Lukket sløjfe','Location','best');
    xlim([0 140]);
    exportgraphics(fig8, 'files/best_pi_tower_wind_minus05.png', 'Resolution', 300);

end
