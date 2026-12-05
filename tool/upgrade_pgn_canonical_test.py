"""Canonical upgrade exports preserve all PGN structure and annotations."""
import unittest
from verify_release_upgrade import canonical_pgn


class CanonicalPgnTest(unittest.TestCase):
    def test_optional_move_number_is_not_a_saved_game_change(self):
        plain = '1. e4 {Opening} (1. d4 {Alternative} d5) e5 *'
        numbered = '1. e4 {Opening} (1. d4 {Alternative} 1... d5) 1... e5 *'
        self.assertEqual(canonical_pgn(plain), canonical_pgn(numbered))

    def test_structure_headers_and_annotations_remain_strict(self):
        base = '[Event "Fixture"]\n\n1. e4 $1 {Note [%clk 0:00:01]} (1. d4 d5) (1. c4 e5) e5 *'
        changed = [
            base.replace('Fixture', 'Other'),
            base.replace('$1', '$2'),
            base.replace('Note', 'Different'),
            base.replace('0:00:01', '0:00:02'),
            base.replace('(1. d4 d5) (1. c4 e5)', '(1. c4 e5) (1. d4 d5)'),
            base.replace('(1. d4 d5)', '(1. d4 d5) (1. d4 d5)'),
            base.replace('d4 d5', 'd4 Nf6'),
        ]
        for value in changed:
            with self.subTest(value=value):
                self.assertNotEqual(canonical_pgn(base), canonical_pgn(value))


if __name__ == '__main__':
    unittest.main()
