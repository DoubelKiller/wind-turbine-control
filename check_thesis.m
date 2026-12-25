function check_thesis()
%CHECK_THESIS Compare six simulations with the original project metrics.
root = fileparts(mfilename('fullpath'));
[kp,ki,wc,pm] = pitch_design();
fprintf('LCD1   Kp %.4f   Ki %.4f   crossover %.4f rad/s   margin %.2f deg\n',kp,ki,wc,pm);
for scenario = ["wind1","wind2","steps"]
    [metrics,trace] = run_thesis(scenario);
    fprintf('\n%s   wind %.3f to %.3f m/s\n',scenario, ...
        min(trace.input.wind_m_s),max(trace.input.wind_m_s));
    disp(metrics)
    if scenario == "wind1"
        source = readmatrix(fullfile(root,'data','wind.csv'),'NumHeaderLines',1);
        assert(max(abs(source-trace.input.wind_m_s)) <= 5.01e-6,'Wind series changed');
        ref = readtable(fullfile(root,'data','reference.csv'),'TextType','string');
        assert(isequal(ref.design,metrics.design));
        expected = ref{:,2:5};
    else
        ref = readtable(fullfile(root,'results',scenario+".csv"),'TextType','string');
        assert(isequal(ref.Regulator,["LCD1";"ChatGPT"]));
        expected = [ref.RMSOmegaError_radps ref.TotalPitchTravel_deg ...
            ref.MaxAbsBetaDot_degps ref.MaxAbsTowerY_m];
    end
    relative = abs(metrics{:,2:5} ./ expected - 1);
    fprintf('Maximum relative differences [RMS, travel, rate, tower] in percent\n')
    disp(100*max(relative,[],1))
    % Allow variation from adaptive solver sampling, especially at peaks.
    assert(all(relative < [0.02 0.03 0.06 0.05],'all'),'Outside regression bounds');
    assert(metrics.rms_error_rad_s(1) < metrics.rms_error_rad_s(2));
    assert(metrics.pitch_travel_deg(1) > metrics.pitch_travel_deg(2));
    for name = ["LCD1","Search"]
        s = trace.(name);
        assert(all(s.pitch_deg >= 0 & s.pitch_deg <= 90));
        assert(all(abs(s.rate_deg_s) <= 8 + 1e-6));
    end
    if scenario == "wind2"
        bands = readtable(fullfile(root,'results','wind2-by-speed.csv'),'TextType','string');
        wind = interp1(trace.input.time_s,trace.input.wind_m_s,trace.LCD1.time_s);
        mask = [wind < 16.74, wind > 17.74] & (trace.LCD1.time_s >= trace.start_s);
        for b = 1:2
            for i = 1:2
                s = trace.(metrics.design(i));
                rmsError = sqrt(mean(s.error_rad_s(mask(:,b)).^2));
                refError = bands.RMSOmegaError_radps(2*(b-1) + i);
                assert(abs(rmsError/refError-1) < 0.03,'Speed-band RMS changed');
            end
        end
    end
end
end
