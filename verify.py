"""Numerical checks against the thesis. Run with Python 3.9 or later."""
import csv
from cmath import phase
from math import degrees, isclose
import unittest

from replay import (GAINS, HERE, STIFFNESS, TOWER_W, WIND_DT, metrics,
                    simulate, wind_series)


def crossover(gains):
    """First unity-gain crossing below the tower mode, using Eq. 100."""
    kp, ki = gains

    def loop(w):
        s = 1j * w
        numerator = -0.04535*s**2 + 0.00211*s - 0.1879
        denominator = s**4 + 10.23*s**3 + 6.457*s**2 + 41.79*s + 1.954
        return -(kp + ki/s) * numerator / denominator

    low, high = 0.2, 1.3
    if not abs(loop(low)) > 1 > abs(loop(high)):
        raise ValueError("No crossing bracketed")
    for _ in range(50):
        mid = (low + high) / 2
        if abs(loop(mid)) > 1:
            low = mid
        else:
            high = mid
    return mid, 180 + degrees(phase(loop(mid)))


class ThesisChecks(unittest.TestCase):
    def test_tower(self):
        # Table 5, fixed pitch with a steady thrust change.
        self.assertAlmostEqual(87537.5 / STIFFNESS * 1000, 48.35, places=2)

    def test_linear_design(self):
        # Table 6 lists these values based on the unrounded design.
        for key, wc, margin in [('LCD1', 0.7495, 60.001), ('Search', 0.7464, 83.135)]:
            actual_wc, actual_margin = crossover(GAINS[key])
            self.assertLess(actual_wc, TOWER_W)
            self.assertAlmostEqual(actual_wc, wc, delta=0.0001)
            self.assertAlmostEqual(actual_margin, margin, delta=0.01)

    def test_nonlinear_replay(self):
        wind = wind_series()
        self.assertEqual((len(wind)-1) * WIND_DT, 700)
        self.assertTrue(all(v == 17.24 for v in wind[:500]))
        self.assertTrue(all(11.4 < v < 25 for v in wind))
        with (HERE / 'data/reference.csv').open(newline='', encoding='ascii') as f:
            rows = list(csv.reader(f))
        self.assertEqual([row[0] for row in rows[1:]], list(GAINS))
        results = {}
        for key, *reference in rows[1:]:
            states = list(simulate(wind, GAINS[key]))
            self.assertEqual(len(states), len(wind))
            for a, b in zip(states, states[1:]):
                self.assertTrue(0 <= b[1] <= 90)
                self.assertLessEqual(abs(b[1] - a[1]), 8 * WIND_DT + 1e-10)
            values = metrics(states)
            self.assertEqual(len(reference), len(values))
            results[key] = values
            # Peaks are more sensitive to the fixed step and output interpolation.
            for val, ref, tol in zip(values, reference, (0.01, 0.01, 0.06, 0.05)):
                with self.subTest(design=key, reference=ref):
                    self.assertTrue(isclose(val, float(ref), rel_tol=tol), (val, ref, tol))
        self.assertLess(results['LCD1'][0], results['Search'][0])
        self.assertGreater(results['LCD1'][1], results['Search'][1])


if __name__ == '__main__':
    unittest.main(verbosity=2)
