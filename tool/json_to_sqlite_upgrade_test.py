import copy
import unittest
from verify_json_to_sqlite_upgrade import check_rows, check_game, preference_values
from verify_release_upgrade import seed_record


class JsonSqliteUpgradeTest(unittest.TestCase):
    def test_migration_preserves_complete_payload_and_allows_new_history(self):
        old={'a':seed_record('1. e4 {[%eval 0.2]} e5 (1... c5 {Keep branch} $3) 2. Nf3 Nc6 *')}
        new=copy.deepcopy(old);new['a']['gameHistory']={'version':1,'playedOn':'2026-12-12'}
        self.assertEqual(1,check_rows(old,new))
        check_game(old['a'],new['a'])
        for mutation in ['drop-game','extra-game','clock','analysis','branch']:
            broken=copy.deepcopy(new)
            if mutation=='drop-game':broken={}
            elif mutation=='extra-game':broken['b']=copy.deepcopy(broken['a'])
            elif mutation=='clock':broken['a']['data']['whiteMillis']-=1
            elif mutation=='analysis':broken['a']['data']['pgn']=broken['a']['data']['pgn'].replace('{[%eval 0.2]}','')
            else:broken['a']['data']['pgn']=broken['a']['data']['pgn'].replace('(1... c5 {Keep branch} $3)','')
            with self.subTest(mutation=mutation),self.assertRaises(ValueError):check_rows(old,broken)

    def test_after_reopening_must_preserve_analysis_and_variations(self):
        before=seed_record('1. e4 {[%eval 0.2]} e5 (1... c5 {Keep branch} $3) 2. Nf3 Nc6 *')
        for removed in ['{[%eval 0.2]}','$3','(1... c5 {Keep branch} $3)']:
            after=copy.deepcopy(before);after['data']['pgn']=after['data']['pgn'].replace(removed,'')
            with self.subTest(removed=removed),self.assertRaises(ValueError):check_game(before,after)

    def test_native_tree_can_replace_duplicate_pgn_without_losing_analysis(self):
        before=seed_record('1. e4 {[%eval 0.2]} e5 $3 2. Nf3 Nc6 *')
        before['data']['tree']={'version':2,'pgn':before['data']['pgn'],'playedPath':[0,0,0,0]}
        after=copy.deepcopy(before)
        for key in ['pgn','positions','uciMoves']:after['data'].pop(key)
        check_game(before,after)
        after['data']['tree']['pgn']=after['data']['tree']['pgn'].replace('{[%eval 0.2]}','')
        with self.assertRaises(ValueError):check_game(before,after)

    def test_reopening_cannot_change_a_result_header(self):
        before=seed_record('1. e4 e5 1-0')
        after=copy.deepcopy(before);after['data']['pgn']=after['data']['pgn'].replace('1-0','0-1')
        with self.assertRaises(ValueError):check_game(before,after)

    def test_preferences_preserve_values_and_types(self):
        values=preference_values(b'<map><boolean name="flutter.multiplePremoves" value="true"/><boolean name="flutter.humanTiming" value="false"/><string name="language">en</string></map>')
        self.assertEqual(('boolean','true'),values['flutter.multiplePremoves'])
        self.assertEqual(('boolean','false'),values['flutter.humanTiming'])
        self.assertEqual(('string','en'),values['language'])
