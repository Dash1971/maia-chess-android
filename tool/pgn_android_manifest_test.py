"""The app exposes in-app PGN pickers, not Android external document receivers."""
from pathlib import Path
import unittest
import xml.etree.ElementTree as ET

ANDROID = '{http://schemas.android.com/apk/res/android}'
REPO = Path(__file__).resolve().parents[1]


class PgnAndroidManifestTest(unittest.TestCase):
    def test_no_external_pgn_receiver_and_single_top_launcher(self):
        root = ET.parse(REPO / 'android/app/src/main/AndroidManifest.xml').getroot()
        activities = root.findall('./application/activity')
        self.assertEqual(len(activities), 1)
        self.assertEqual(activities[0].get(ANDROID + 'launchMode'), 'singleTop')
        actions = {node.get(ANDROID + 'name')
                   for node in root.findall('./application/activity/intent-filter/action')}
        self.assertEqual(actions, {'android.intent.action.MAIN'})


if __name__ == '__main__':
    unittest.main()
