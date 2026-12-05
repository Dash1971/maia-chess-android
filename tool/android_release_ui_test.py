import copy
import importlib.util
from pathlib import Path
import unittest
import xml.etree.ElementTree as ET

spec = importlib.util.spec_from_file_location('operator_ui', Path(__file__).with_name('android_release_ui.py'))
u = importlib.util.module_from_spec(spec)
spec.loader.exec_module(u)


def xml(*nodes, package='app'):
    root = ET.Element('hierarchy')
    window = ET.SubElement(root, 'node', {'bounds': '[0,0][412,892]', 'package': package})
    for attrs in nodes:
        ET.SubElement(window, 'node', dict({'bounds': '[16,120][300,170]', 'enabled': 'true', 'package': package}, **attrs))
    return ET.tostring(root)


class Clock:
    value = 0
    def now(self): return self.value
    def sleep(self, duration): self.value += duration


class UiTests(unittest.TestCase):
    def test_home_first_restore_selects_the_observed_recent_row(self):
        states = [xml({'text': 'Analysis Board'}, {'text': 'Recent games'}),
                  xml({'text': 'Recent games'}, {'content-desc': 'Unknown date\nPlayer — Maia 700\nIncomplete'})]
        clicks = []
        def select(node):
            clicks.append(node.get('text') or node.get('content-desc'))
            if len(clicks) == 1: states.pop(0)
        u.open_recent_game(lambda: states[0], select, 'Player — Maia 700')
        self.assertEqual(clicks, ['Recent games', 'Unknown date\nPlayer — Maia 700\nIncomplete'])

    def test_restore_does_not_select_a_different_or_offscreen_game(self):
        for row in ({'text': 'Player — Maia 800'},
                    {'text': 'Player — Maia 700', 'bounds': '[16,930][300,970]'}):
            states = [xml({'text': 'Analysis Board'}, {'text': 'Recent games'}), xml(row)]
            clicks = []; clock = Clock()
            def select(node): clicks.append(node); states.pop(0)
            with self.subTest(row=row), self.assertRaises(TimeoutError):
                u.open_recent_game(lambda: states[0], select, 'Player — Maia 700',
                                   timeout=1, clock=clock.now, sleep=clock.sleep)
            self.assertEqual(len(clicks), 1)

    def test_restore_rejects_ambiguous_rows(self):
        states = [xml({'text': 'Analysis Board'}, {'text': 'Recent games'}),
                  xml({'text': 'Player — Maia 700\n1-0'}, {'text': 'Player — Maia 700\n0-1'})]
        with self.assertRaisesRegex(ValueError, 'ambiguous'):
            u.open_recent_game(lambda: states[0], lambda n: states.pop(0), 'Player — Maia 700')

    def test_label_below_viewport_is_not_tapped(self):
        root = ET.fromstring(xml({'text': 'Save', 'bounds': '[16,930][300,970]'}, {'text': 'Save'}))
        self.assertEqual(u.visible_label(root, 'Save').get('bounds'), '[16,120][300,170]')

    def test_native_all_caps_can_be_matched_explicitly(self):
        self.assertEqual(u.visible_label(ET.fromstring(xml({'text': 'READ CLIPBOARD'})), 'Read clipboard', fold_case=True).get('text'), 'READ CLIPBOARD')

    def test_review_readiness_accepts_both_titles_and_requires_real_controls(self):
        for title in ('Analysis Board', 'Game review'):
            root = ET.fromstring(xml({'text': title}, {'text': 'Computer analysis'}, {'text': 'Share and export'}))
            self.assertTrue(u.has_controls(root, ['Computer analysis', 'Share and export'], package='app'))
        self.assertFalse(u.has_controls(ET.fromstring(xml({'text': 'Analysis Board'})), ['Computer analysis']))

    def test_missing_checkbox_metadata_is_a_failure_not_an_unchecked_box(self):
        with self.assertRaises(ValueError): u.checkbox_state(ET.fromstring(xml({'text': 'Include analysis'})), 'Include analysis')

    def test_checked_and_unchecked_are_distinct_observed_states(self):
        for state in (True, False):
            root = ET.fromstring(xml({'text': 'Include analysis', 'checkable': 'true', 'checked': str(state).lower()}))
            self.assertEqual(u.checkbox_state(root, 'Include analysis')[1], state)

    def test_sole_share_receiver_needs_no_destination_caption_or_extra_tap(self):
        events = []
        u.receive_share(lambda: xml({'text': 'Received'}, package='probe'), events.append,
            package='probe', label='Probe', receipt='Received')
        self.assertEqual(events, [])

    def test_real_chooser_is_selected_then_delivery_is_required(self):
        current = [xml({'text': 'Probe'}, package='android')]; clicks = []
        def select(node): clicks.append(node.get('text')); current[0] = xml({'text': 'Received'}, package='probe')
        u.receive_share(lambda: current[0], select, package='probe', label='Probe', receipt='Received')
        self.assertEqual(clicks, ['Probe'])

    def test_receiver_title_while_loading_is_not_a_chooser_item(self):
        states = iter([xml({'text': 'Probe'}, package='probe'), xml({'text': 'Received'}, package='probe')]); clicks = []; c = Clock()
        u.receive_share(lambda: next(states), clicks.append, package='probe', label='Probe', receipt='Received', clock=c.now, sleep=c.sleep)
        self.assertEqual(clicks, [])

    def test_receipt_in_another_package_is_not_delivery(self):
        c = Clock()
        with self.assertRaises(TimeoutError):
            u.receive_share(lambda: xml({'text': 'Received'}, package='wrong'), lambda n: self.fail('unexpected click'),
                package='probe', label='Probe', receipt='Received', timeout=1, clock=c.now, sleep=c.sleep)


class StorageContractTests(unittest.TestCase):
    def test_live_analysis_uses_checkpoint_and_archive_phase_uses_archive(self):
        active = {'id': 'game', 'data': {'session': {'pgn': 'new [%eval 0.3]'}}}
        archived = {'id': 'game', 'data': {'pgn': 'old'}}; before = copy.deepcopy((active, archived))
        self.assertIs(u.persisted_snapshot(active, [archived], 'game', phase='current'), active)
        self.assertIs(u.persisted_snapshot(active, [archived], 'game', phase='archive'), archived)
        self.assertEqual((active, archived), before)

    def test_home_tombstone_uses_the_existing_archive(self):
        archived = {'id': 'game', 'data': {'pgn': 'saved'}}
        self.assertIs(u.persisted_snapshot({'id': 'game', 'data': None}, [archived], 'game', phase='archive'), archived)

    def test_current_checkpoint_cannot_be_proved_by_an_archive(self):
        archived = {'id': 'game', 'data': {'pgn': 'old [%eval 0.3]'}}
        for active in (None, {}, {'id': 'game'}, {'id': 'game', 'data': None},
                       {'id': 'game', 'data': 'invalid'},
                       {'id': 'other', 'data': {'pgn': 'wrong'}}):
            with self.subTest(active=active), self.assertRaises(ValueError):
                u.persisted_snapshot(active, [archived], 'game', phase='current')

    def test_another_game_cannot_supply_the_requested_analysis(self):
        with self.assertRaises(ValueError): u.persisted_snapshot({'id': 'other', 'data': {'pgn': 'wrong'}}, [], 'game', phase='current')

    def test_existing_document_cannot_pass_a_new_save_check(self):
        with self.assertRaises(ValueError): u.fresh_document_name('beta13', lambda name: True, token='known')

    def test_two_saves_get_different_task_owned_names(self):
        first = u.fresh_document_name('beta13', lambda name: False)
        second = u.fresh_document_name('beta13', lambda name: False)
        self.assertNotEqual(first, second); self.assertTrue(first.endswith('.pgn'))

    def test_document_names_cannot_escape_the_task_namespace(self):
        with self.assertRaises(ValueError): u.fresh_document_name('../unrelated', lambda name: False)


class VmAuditCommandTests(unittest.TestCase):
    def test_optional_audit_always_enables_vm_service_and_preserves_channel_arguments(self):
        import os
        import subprocess
        import tempfile
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory); fake = folder / 'flutter'; output = folder / 'args'
            fake.write_text('#!/usr/bin/env python3\nimport os,sys,json\nfrom pathlib import Path\nPath(os.environ["AUDIT_ARGS"]).write_text(json.dumps(sys.argv[1:]))\n')
            fake.chmod(0o755)
            env = dict(os.environ, FLUTTER_BIN=str(fake), AUDIT_ARGS=str(output))
            import json
            for flavor in ('preview', 'stable', ''):
                with self.subTest(flavor=flavor):
                    subprocess.run(['bash', str(Path(__file__).with_name('run_classification_vm_audit.sh')),
                                    '--flavor', flavor, '--reporter', 'expanded'], env=env, check=True)
                    self.assertEqual(json.loads(output.read_text()), ['test',
                        'tool/hardening/classification/worker_lifecycle_test.dart', '--enable-vmservice',
                        '--flavor', flavor, '--reporter', 'expanded'])


if __name__ == '__main__': unittest.main()
