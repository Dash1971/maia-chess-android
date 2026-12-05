import unittest

from verify_release_upgrade import semantics


class UpgradeClockSemanticsTest(unittest.TestCase):
    def test_equivalent_clock_precision_preserves_semantics_but_changed_time_does_not(self):
        def game(clock):
            return '1. e4 {Kept prose [%clk ' + clock + ']} *'
        self.assertEqual(semantics(game('0:00:06.900')), semantics(game('0:00:06.9')))
        self.assertEqual(semantics(game('0:00:06.000')), semantics(game('0:00:06')))
        self.assertNotEqual(semantics(game('0:00:06.900')), semantics(game('0:00:06.901')))

    def test_prose_unknown_commands_and_nags_remain_exact(self):
        source = '1. e4 $14 {Value 6.900 [%unknown 6.900] [%clk 0:00:06.900]} *'
        self.assertNotEqual(semantics(source), semantics(source.replace('Value 6.900', 'Value 6.9')))
        self.assertNotEqual(semantics(source), semantics(source.replace('[%unknown 6.900]', '[%unknown 6.9]')))
        self.assertNotEqual(semantics(source), semantics(source.replace('$14', '$15')))


if __name__ == '__main__':
    unittest.main()
