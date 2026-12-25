"""Rebuild the post-thesis sensitivity chart from paired Simulink runs."""
import argparse
import csv
from math import isfinite
from pathlib import Path
from statistics import median

ROOT = Path(__file__).resolve().parent
FIGURE = ROOT / 'figures/wind-sweep.svg'
FAMILIES = {'wind1': range(101, 121), 'wind2': range(201, 221)}


def load_pairs(path):
    with path.open(encoding='ascii', newline='') as handle:
        rows = list(csv.DictReader(handle))
    ids = [(r['family'], int(r['seed'])) for r in rows]
    if sorted(ids) != [(family, i) for family, ids_for_family in FAMILIES.items()
                       for i in ids_for_family]:
        raise ValueError('Expected exactly one pair per profile and seed')
    pairs = {key: [] for key in FAMILIES}
    for row in rows:
        values = {k: float(v) for k, v in row.items() if k not in ('family', 'seed')}
        if len(values) != 8 or not all(isfinite(x) and x > 0 for x in values.values()):
            raise ValueError('Expected eight positive finite measurements')
        if max(values['lcd_rate_deg_s'], values['search_rate_deg_s']) > 8.000001:
            raise ValueError('Pitch rate exceeds the actuator limit')
        def change(field):
            return 100 * (values['lcd_' + field] / values['search_' + field] - 1)
        pairs[row['family']].append((int(row['seed']), change('travel_deg'),
                                     -change('rms_rad_s'), change('tower_m')))
    return pairs


def render(pairs):
    svg = [
        '<svg xmlns="http://www.w3.org/2000/svg" width="1040" height="565" viewBox="0 0 1040 565" role="img" aria-labelledby="title description">',
        '<title id="title">Rotor speed error reduction versus additional blade pitch travel</title>',
        '<desc id="description">Each point compares LCD1 with Search on the same simulated wind. Circles show profile 1 and diamonds show profile 2.</desc>',
        '<rect width="1040" height="565" fill="#f8fbfc" rx="14"/>',
        '<g font-family="Arial, Helvetica, sans-serif" fill="#112e45">',
    ]
    def text(x, y, label, size=17, anchor='start', color='#112e45', bold=400):
        svg.append(f'<text x="{x}" y="{y}" text-anchor="{anchor}" font-size="{size}" fill="{color}" font-weight="{bold}">{label}</text>')

    text(32, 44, 'What changes when the turbulence changes?', 28, bold=700)
    text(32, 76, '40 paired inputs   /   80 Simulink runs   /   LCD1 relative to Search', 18, color='#486279')
    text(82, 124, 'Reduction in RMS speed error (%)', 18, bold=600)
    def x(v):
        return 84 + 15.1 * (v-10)
    def y(v):
        return 471 - 7.25 * (v-35)
    for i in range(10, 51, 5):
        svg.append(f'<path d="M{x(i)} {y(80)}V471" stroke="#d3e2e8"/>')
        text(x(i), 497, i, 16, 'middle')
    for i in range(35, 81, 5):
        svg.append(f'<path d="M84 {y(i)}H688" stroke="#d3e2e8"/>')
        text(66, y(i)+5, i, 16, 'end')
    text(386, 538, 'Additional pitch travel (%)', 18, 'middle', bold=600)
    for index,(family, data) in enumerate(pairs.items()):
        color = ['#00776e', '#b34a0d'][index]
        def marker(a, b):
            if index == 0:
                shape = f'<circle cx="{a:.2f}" cy="{b:.2f}" r="6"'
            else:
                shape = f'<path d="M{a:.2f} {b-8:.2f}l8 8 -8 8 -8 -8Z"'
            svg.append(shape + f' fill="{color}" fill-opacity=".85" stroke="white" stroke-width="1.25"/>')
        for seed, travel, error, _ in data:
            if not (10 <= travel <= 50 and 35 <= error <= 80):
                raise ValueError(f'Expand chart limits for seed {seed}')
            marker(x(travel), y(error))
        travel = [a[1] for a in data]
        reduction = [a[2] for a in data]
        h = 146 + index*182
        marker(742, h)
        text(761, h+6, f'Profile {index+1}   ·   20 pairs', 20, color=color, bold=700)
        text(733, h+55, f'{median(reduction):.1f}% lower error', 23, bold=600)
        text(733, h+89, f'{median(travel):.1f}% more travel', 21)
        text(733, h+121, 'Median paired changes', 16, color='#486279')
        print(f'{family}  RMS reduction {median(reduction):.2f}%  extra travel {median(travel):.2f}%')
    svg.append('</g></svg>')
    return '\n'.join(svg) + '\n'


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Verify the committed plot')
    args = parser.parse_args()
    pairs = load_pairs(ROOT / 'results/wind-sweep.csv')
    chart = render(pairs)
    if args.check:
        if chart != FIGURE.read_text(encoding='utf-8'):
            raise SystemExit('Regenerate figures/wind-sweep.svg with python3 sweep_report.py')
    else:
        FIGURE.write_text(chart, encoding='utf-8')
