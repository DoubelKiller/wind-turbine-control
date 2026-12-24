function [Kp, Ki, wc, margin] = pitch_design()
%PITCH_DESIGN Recalculate the tower-aware PI from the BSc project's Eq. 100.
% Adapted from the project's frequency-domain tuning script for a single
% operating point. Uses base MATLAB functions, with no Simulink dependency.
%
% For feedback on reference minus speed, use the positive equivalent plant
% -G. In the physical model the PI acts on speed minus reference instead.

Ni = 2;
target = 60;  % desired phase margin [deg]
num = [-0.04535, 0.00211, -0.1879];
den = [1, 10.23, 6.457, 41.79, 1.954];
plant = @(w) -polyval(num, 1i*w) ./ polyval(den, 1i*w);
piPhase = -atand(1/Ni);
phaseError = @(w) rad2deg(angle(plant(w))) + piPhase + 180 - target;
wc = fzero(phaseError, [0.2, 1.3]);  % bracket below the first tower mode

Ti = Ni/wc;
Kp = 1/(abs(plant(wc))*sqrt(1 + 1/Ni^2));
Ki = Kp/Ti;
L = plant(wc) * (Kp + Ki/(1i*wc));
margin = 180 + rad2deg(angle(L));
assert(abs(abs(L) - 1) < 1e-8 && abs(margin - target) < 1e-6);
assert(abs(Kp - 148.9421) < 0.02 && abs(Ki - 55.8162) < 0.02);
end
