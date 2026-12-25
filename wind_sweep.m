function trials = wind_sweep()
%WIND_SWEEP Compare the two fixed designs on 40 additional wind inputs.
% I use different seeds for the two profile families. Within each pair the
% input, initial state, analysis window and output grid stay identical.
% Neither the controller gains nor the deterministic mean profiles change.
families = ["wind1","wind2"];
seeds = [101:120; 201:220];
count = numel(seeds);
family = strings(count,1);
seed = zeros(count,1);
values = zeros(count,8);
i = 0;
for f = 1:numel(families)
    for k = 1:size(seeds,2)
        i = i+1;
        family(i) = families(f);
        seed(i) = seeds(f,k);
        [m,s] = run_thesis(family(i),seed(i));
        assert(isequal(m.design,["LCD1";"Search"]));
        assert(all(isfinite(m{:,2:5}) & m{:,2:5} > 0,'all'));
        assert(all(m.peak_rate_deg_s <= 8 + 1e-6));
        assert(all(s.input.wind_m_s >= 11.4 & s.input.wind_m_s <= 25));
        values(i,:) = [m{1,2:5} m{2,2:5}];
        fprintf('Finished %s, seed %d (%d of %d pairs)\n',family(i),seed(i),i,count);
    end
end
labels = {'lcd_rms_rad_s','lcd_travel_deg','lcd_rate_deg_s','lcd_tower_m', ...
          'search_rms_rad_s','search_travel_deg','search_rate_deg_s','search_tower_m'};
trials = [table(family,seed) array2table(values,'VariableNames',labels)];
assert(numel(unique(seed)) == count && ~any(seed == 7));
for name = families
    t = trials(trials.family == name,:);
    reduction = 100*(1-t.lcd_rms_rad_s./t.search_rms_rad_s);
    travel = 100*(t.lcd_travel_deg./t.search_travel_deg-1);
    fprintf('%s   median RMS reduction %.2f%%   median extra travel %.2f%%\n', ...
        name,median(reduction),median(travel));
end
end
