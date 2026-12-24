"""Render the 500–580 s disturbance window directly from simulated states."""
from replay import HERE, GAINS, WIND_DT, SPEED_REF, wind_series, simulate


def render():
    wind = wind_series()
    runs = [list(simulate(wind, gains)) for gains in GAINS.values()]
    ink, dim, guide = '#122d46', '#475f72', '#d2dfe6'
    teal, orange = '#007974', '#b75012'
    svg = [
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1060 735" '
        'width="1060" height="735" role="img" aria-labelledby="title detail">',
        '<title id="title">Rotor regulation through a wind speed drop</title>',
        '<desc id="detail">The faster integral action of LCD1 reduces rotor speed error '
        'during a drop in synthetic wind speed around 546 seconds.</desc>',
        '<rect width="1060" height="735" fill="#ffffff" rx="14"/>',
        '<g font-family="Arial, Helvetica, sans-serif">',
    ]

    def text(x, y, label, size=17, colour=dim, weight=400, align='start'):
        svg.append(f'<text x="{x}" y="{y}" text-anchor="{align}" font-size="{size}" '
                   f'font-weight="{weight}" fill="{colour}">{label}</text>')

    def line(x1, y1, x2, y2, stroke=guide, width=1, dash='none'):
        svg.append(f'<path d="M{x1:.1f} {y1:.1f}L{x2:.1f} {y2:.1f}" '
                   f'stroke="{stroke}" stroke-width="{width}" stroke-dasharray="{dash}"/>')

    text(32, 39, 'When wind speed falls', 27, ink, 700)
    text(32, 67, 'Python replay   /   80 seconds of the 700 s input', 18)
    line(702, 48, 746, 48, teal, 4)
    text(758, 54, 'LCD1', 19, ink, 700)
    line(862, 48, 916, 48, orange, 4, '9 5')
    text(929, 54, 'Search', 19, ink, 700)

    def x(t):
        return 95 + (t - 500) * 11.5

    def panel(top, title, low, high, ticks, traces):
        def y(v):
            return top + 139 * (high - v) / (high - low)
        text(32, top - 18, title, 19, ink, 600)
        svg.append(f'<rect x="{x(540)}" y="{top}" width="{x(550)-x(540)}" '
                   'height="139" fill="#eaf3f6"/>')
        for v in ticks:
            line(x(500), y(v), x(580), y(v), dim if v == 0 else guide)
            text(81, y(v)+6, f'{v:g}', 16, dim, 400, 'end')
        for t in range(500, 581, 10):
            line(x(t), top, x(t), top+139)
        for values, colour, dash in traces:
            points = ' '.join(f'{x(i*WIND_DT):.1f},{y(values[i]):.1f}'
                              for i in range(10000, 11601, 2))
            svg.append(f'<polyline points="{points}" stroke="{colour}" '
                       f'stroke-width="2.8" fill="none" stroke-dasharray="{dash}" '
                       'stroke-linecap="round" stroke-linejoin="round"/>')

    panel(124, 'Wind speed  ·  m/s', 14, 22, [14, 16, 18, 20, 22], [(wind, ink, 'none')])
    styles = [(teal, 'none'), (orange, '8 5')]
    panel(321, 'Rotor speed error  ·  rad/s', -0.08, 0.04, [-0.08, -0.04, 0, 0.04],
          [([s[0]-SPEED_REF for s in run], *style) for run, style in zip(runs, styles)])
    panel(518, 'Blade pitch  ·  degrees', 5, 30, [5, 10, 15, 20, 25, 30],
          [([s[1] for s in run], *style) for run, style in zip(runs, styles)])
    for t in range(500, 581, 10):
        text(x(t), 683, t, 17, dim, 400, 'middle')
    text(555, 718, 'Time  ·  seconds', 18, ink, 600, 'middle')
    svg.extend(['</g>', '</svg>'])
    return '\n'.join(svg) + '\n'


if __name__ == '__main__':
    (HERE / 'figures/response.svg').write_text(render(), encoding='utf-8')
