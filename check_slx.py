"""Static checks of the archived SLX sources. Does not launch Simulink."""
from pathlib import Path
import unittest
from xml.etree import ElementTree as ET
from zipfile import ZipFile

from replay import GAINS

MODELS = Path(__file__).resolve().parent / 'models'


class ModelChecks(unittest.TestCase):
    def inspect_model(self, filename, tuning, suffix):
        with ZipFile(MODELS / filename) as archive:
            self.assertIsNone(archive.testzip())
            root = ET.fromstring(archive.read('simulink/systems/system_root.xml'))
            pi = root.find('./Block[@Name="PID Controller"]/InstanceData')
            self.assertIsNotNone(pi)
            values = {p.get('Name'): p.text for p in pi.findall('P')}
            self.assertEqual(values['Controller'], 'PI')
            self.assertEqual((float(values['P']), float(values['I'])), tuple(GAINS[tuning]))
            self.assertEqual(values['AntiWindupMode'], 'back-calculation')
            self.assertEqual(values['LimitOutput'], 'on')
            self.assertEqual(float(values['LowerSaturationLimit']), -19.38)
            self.assertEqual(float(values['UpperSaturationLimit']), 70.62)
            self.assertEqual(root.findtext('./Block[@BlockType="FromWorkspace"]/P[@Name="VariableName"]'), 'wind_ts')
            outputs = root.findall('./Block[@BlockType="ToWorkspace"]')
            expected = {'omega_sim_ol_tower', 'beta_ref_sim_cl', 'beta_sim_cl', 'vind',
                        'vind_eff', 'FT', 'tower_y_sim', 'tower_ydot_sim'}
            self.assertEqual({block.findtext('./P[@Name="VariableName"]') for block in outputs},
                             {key + suffix for key in expected})
            for block in outputs:
                self.assertEqual(block.findtext('./P[@Name="SaveFormat"]'), 'Timeseries')
            # Compare the five subsystem definitions independent of root-level scopes and logging.
            plant = {}
            for block in root.findall('./Block[@BlockType="SubSystem"]'):
                ref = block.find('System').get('Ref')
                plant[block.get('Name')] = archive.read(f'simulink/systems/{ref}.xml')
            self.assertEqual(set(plant), {'RotorDynamics', 'PowerCalc', 'PitchActuator',
                                          'TowerDynamics', 'Aerodynamics'})
            return plant

    def test_controlled_comparison(self):
        lcd = self.inspect_model('HERE_dynamik_PI.slx', 'LCD1', '')
        search = self.inspect_model('HERE_dynamik_GPT.slx', 'Search', '_gpt')
        for name in lcd:
            with self.subTest(subsystem=name):
                self.assertEqual(lcd[name], search[name])


if __name__ == '__main__':
    unittest.main(verbosity=2)
