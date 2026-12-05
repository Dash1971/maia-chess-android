"""Derived natural-result markers must not hide any changed game outcome."""
import unittest
from verify_release_upgrade import same_forced_result


class RecordedResultTest(unittest.TestCase):
    def test_natural_checkmate_can_use_either_derived_marker(self):
        pgn = '[Result "0-1"]\n\n1. f3 e5 2. g4 Qh4# 0-1'
        a, b = {'pgn': pgn, 'forcedResult': None}, {'pgn': pgn, 'forcedResult': '0-1'}
        self.assertTrue(same_forced_result(a, b))
        self.assertTrue(same_forced_result(b, a))
        self.assertFalse(same_forced_result(a, {**b, 'forcedResult': '1-0'}))
        self.assertFalse(same_forced_result(a, {**b, 'pgn': pgn.replace('0-1', '1/2-1/2')}))

    def test_nonterminal_forced_result_remains_exact(self):
        pgn = '[Result "1-0"]\n\n1. e4 1-0'
        a = {'pgn': pgn, 'forcedResult': '1-0'}
        self.assertTrue(same_forced_result(a, a))
        self.assertFalse(same_forced_result(a, {**a, 'forcedResult': None}))
        self.assertFalse(same_forced_result(a, {**a, 'forcedResult': '0-1'}))


if __name__ == '__main__':
    unittest.main()
