#!/usr/bin/env python3
"""Exercise Stable 2.7 JSON -> 2.8 SQLite on a disposable ARM64 emulator.

Operator driver. Temporary test signing only; never loads the production key.
"""
import argparse
import copy
import json
import os
from pathlib import Path
import re
import shlex
import sqlite3
import tempfile
import time
import xml.etree.ElementTree as ET

from android_release_ui import wait_snapshot, visible_label
from release_common import apk_identity, file_digest, require, run, sdk_arguments, sdk_tools, write_report
from verify_release_upgrade import emulator_preflight, seed_record, semantics, recorded_line, same_forced_result, parse_pgn

SETTINGS = {'flutter.multiplePremoves': ('boolean', 'true'),
            'flutter.humanTiming': ('boolean', 'false'),
            'flutter.gameSoundsV1': ('boolean', 'false')}


def preference_values(raw):
    return {n.attrib['name']: (n.tag, n.get('value') if n.get('value') is not None else n.text)
            for n in ET.fromstring(raw)}


def check_rows(before, after):
    require(before.keys() == after.keys(), 'Migrated game IDs/count changed.')
    for identity, old in before.items():
        new = after[identity]
        # The outer historical date can be added, but existing payloads must
        # survive the migration exactly, including analysis, clocks and branches.
        for field, value in old.items():
            require(new.get(field) == value, f'Migration changed {identity}.{field}')
    return len(before)


def game_payload(record):
    data = copy.deepcopy(record['data'])
    # Preview intentionally removes the duplicate PGN/move arrays when a native
    # tree is saved. Reconstruct only the operator's comparison view; never
    # rewrite the app's data or accept a missing/unsupported tree.
    if 'pgn' not in data:
        tree = data.get('tree')
        require(isinstance(tree, dict) and tree.get('version') == 2 and
                isinstance(tree.get('pgn'), str), 'No supported saved PGN/tree')
        data['pgn'] = tree['pgn']
    return data


def check_game(before, after):
    old_data, new_data = game_payload(before), game_payload(after)
    require(recorded_line(old_data) == recorded_line(new_data), 'Played moves/positions changed.')
    for field in ('clockHistory','whiteMillis','blackMillis'):
        require(old_data.get(field)==new_data.get(field),f'Saved {field} changed after reopening')
    require(same_forced_result(old_data,new_data),'Saved result changed after reopening')
    require(parse_pgn(old_data['pgn']).headers['Result']==parse_pgn(new_data['pgn']).headers['Result'],'PGN result changed after reopening')
    old, paths = semantics(old_data['pgn'])
    new, new_paths = semantics(new_data['pgn'])
    require(paths.keys() == new_paths.keys(), 'PGN branches changed.')
    for path, notes in old.items():
        require(path in new and notes['comments'] <= new[path]['comments'] and
                notes['starting'] <= new[path]['starting'] and notes['nags'] == new[path]['nags'],
                'Saved analysis/comment/NAG changed.')


def main():
    p = argparse.ArgumentParser(description=__doc__)
    sdk_arguments(p)
    p.add_argument('--baseline-apk', type=Path, required=True)
    p.add_argument('--candidate-apk', type=Path, required=True)
    p.add_argument('--analysis-pgn', type=Path, required=True)
    p.add_argument('--serial', required=True)
    p.add_argument('--ui-jar', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--allow-reset-test-app', action='store_true')
    a = p.parse_args()
    require(not a.output.exists(), 'Use a fresh evidence directory.')
    a.output.mkdir(parents=True)
    report = {'operator_sha256': file_digest(Path(__file__)), 'status': 'running', 'scope': 'Actual release APKs, disposable same test signer; code/data upgrade only, not production certificate qualification'}
    sdk, tools = sdk_tools(a.sdk_root, a.build_tools_version)
    adb = sdk / 'platform-tools/adb'
    def cmd(*args, timeout=90): return run(adb, '-s', a.serial, *args, timeout=timeout)
    def shell(*args): return cmd('shell', shlex.join(str(x) for x in args))
    def stage(name):
        report['stage'] = name; print(name, flush=True)
        write_report(a.output/'progress.json', report)
    def exists(path): return shell('sh','-c','test -f "$1" && printf present || printf absent','sh',path)==b'present'
    def read(path): return cmd('exec-out','cat',path)
    def screenshot(name): (a.output/(name+'.png')).write_bytes(cmd('exec-out','screencap','-p'))
    def snapshot():
        raw=shell('sh','-c','CLASSPATH=/data/local/tmp/stable28-upgrade-ui.jar app_process /system/bin FastDump')
        return raw
    def select(node):
        b=list(map(int,re.findall(r'\d+',node.get('bounds',''))));require(len(b)==4,'No observed bounds')
        shell('input','tap',(b[0]+b[2])//2,(b[1]+b[3])//2)
    def labels(root): return [n.get('content-desc') or n.get('text') or '' for n in root.iter('node')]
    def wait_home(): return wait_snapshot(snapshot,lambda r:'Recent games' in labels(r) and 'Analysis Board' in labels(r),timeout=30)
    def open_game(elo):
        select(visible_label(wait_home(),'Recent games'))
        titles={f'Player — Maia {elo}',f'Maia {elo} — Player',f'vs Maia {elo}'}
        def rows(root):
            return [n for n in root.iter('node') if any(line in titles for line in
                    (n.get('content-desc') or n.get('text') or '').splitlines())]
        root=wait_snapshot(snapshot,lambda r:bool(rows(r)),timeout=30)
        hits=rows(root);require(len(hits)==1,'Game row ambiguous');select(hits[0])
        return wait_snapshot(snapshot,lambda r:'Recent games' not in labels(r) and
                             any('Maia3' in x or x in ('Game review','Analysis Board') for x in labels(r)),timeout=30)
    touched=False
    package=a.package
    app='/data/user/0/'+package; sessions=app+'/files/sessions'
    prefs=app+'/shared_prefs/FlutterSharedPreferences.xml'
    def stop(): shell('am','force-stop',package)
    def launch(identity): shell('am','start','-W','-n',package+'/'+identity['activity']);wait_home()
    def own(path): shell('chown','-R',uid+':'+uid,path);shell('chcon','-R',context,path)
    def push(raw,path,name):
        source=a.output/name;source.write_bytes(raw);cmd('push',source,path);own(path)
    def archived_json():
        return {key:json.loads(read(sessions+'/games/'+key+'.json')) for key in records}
    def database(phase):
        folder=a.output/phase;folder.mkdir()
        for suffix in ('','-wal','-shm'):
            name='games.db'+suffix;path=sessions+'/'+name
            if exists(path):(folder/name).write_bytes(read(path))
        require((folder/'games.db').exists(),'No migrated database.')
        with sqlite3.connect(folder/'games.db') as db:
            require(db.execute('PRAGMA quick_check').fetchone()[0]=='ok','SQLite integrity failed')
            rows={identity:json.loads(data) for identity,data in db.execute('SELECT id,data FROM game')}
        # Keep compact JSON, not full copied SQLite/WAL files.
        for f in folder.iterdir(): f.unlink()
        write_report(folder/'records.json',rows)
        return rows
    def check_preferences():
        values=preference_values(read(prefs))
        require(all(values.get(k)==v for k,v in SETTINGS.items()),'Saved setting changed.')
        return {k:values[k] for k in SETTINGS}
    try:
        stage('Checking actual APKs and isolated emulator')
        identities=[apk_identity(x,tools) for x in (a.baseline_apk,a.candidate_apk)]
        require(all(i['name']==package and not i['debuggable'] for i in identities),'Expected same Stable release package')
        require(identities[0]['versionName']=='2.7.1' and identities[1]['versionName']=='2.8.0','Expected 2.7.1 -> 2.8.0')
        require(int(identities[1]['versionCode'])>int(identities[0]['versionCode']),'Version code must advance')
        report.update(identities=identities,baseline_sha256=file_digest(a.baseline_apk),candidate_sha256=file_digest(a.candidate_apk),analysis_pgn_sha256=file_digest(a.analysis_pgn))
        emulator_preflight(shell,a.allow_reset_test_app)
        cmd('root');cmd('wait-for-device');require(shell('id','-u').strip()==b'0','No emulator root')
        touched=True
        cmd('push',a.ui_jar,'/data/local/tmp/stable28-upgrade-ui.jar')
        java=Path(os.environ['JAVA_HOME'])/'bin/keytool'
        with tempfile.TemporaryDirectory(prefix='storage-upgrade-sign-') as tmp:
            tmp=Path(tmp);key=tmp/'test.keystore'
            run(java,'-genkeypair','-keystore',key,'-storepass','android','-keypass','android','-alias','upgrade-test','-keyalg','RSA','-keysize','2048','-validity','2','-dname','CN=Disposable upgrade test','-noprompt')
            signed=[]
            for i,apk in enumerate((a.baseline_apk,a.candidate_apk)):
                out=tmp/f'{i}.apk'
                run(tools/'apksigner','sign','--alignment-preserved','true','--ks',key,'--ks-key-alias','upgrade-test','--ks-pass','pass:android','--v1-signing-enabled','false','--v2-signing-enabled','true','--v3-signing-enabled','true','--v4-signing-enabled','false','--out',out,apk)
                run(tools/'apksigner','verify',out);signed.append(out)
            stage('Installing published 2.7.1 code with disposable test signature')
            if ('package:'+package) in shell('pm','list','packages',package).decode():cmd('uninstall',package)
            cmd('install','--no-incremental',signed[0],timeout=180)
            launch(identities[0]);stop()
            uid=shell('stat','-c','%u',app).decode().strip();context=shell('ls','-Zd',app).decode().split()[0]
            records={}
            analysis=a.analysis_pgn.read_text()
            analysis_notes,_=semantics(analysis)
            evaluations=sum(any('[%eval ' in c for c in n['comments']) for n in analysis_notes.values())
            brilliants=sum(3 in n['nags'] for n in analysis_notes.values())
            require(evaluations>0 and brilliants>0,'Analysis fixture must contain real saved evaluations and Brilliant NAGs')
            report['saved_analysis_fixture']={'evaluated_positions':evaluations,'brilliant_moves':brilliants}
            fixtures=[('unfinished',700,(Path(__file__).parent/'hardening/fixtures/incomplete_game.pgn').read_text()),
                      ('analysed',900,a.analysis_pgn.read_text()),
                      ('checkmate',800,(Path(__file__).parent/'hardening/fixtures/checkmate.pgn').read_text()),
                      ('unopened',1100,'1. d4 d5 2. c4 e6 1-0')]
            shell('mkdir','-p',sessions+'/games',app+'/shared_prefs')
            own(sessions);own(app+'/shared_prefs')
            for identity,elo,pgn in fixtures:
                record=seed_record(pgn);record['id']='stable28-'+identity;record['data']['elo']=elo;records[record['id']]=record
                push(json.dumps(record).encode(),sessions+'/games/'+record['id']+'.json','seed-'+identity+'.json')
            push(json.dumps(records['stable28-unfinished']).encode(),sessions+'/active.json','seed-active.json')
            tree=ET.fromstring(read(prefs)) if exists(prefs) else ET.Element('map')
            for name,(tag,value) in SETTINGS.items():
                for n in list(tree):
                    if n.get('name')==name:tree.remove(n)
                ET.SubElement(tree,tag,{'name':name,'value':value})
            push(ET.tostring(tree),prefs,'seed-preferences.xml')
            for identity,elo in [('unfinished',700),('analysed',900),('checkmate',800)]:
                launch(identities[0]);open_game(elo);screenshot('baseline-'+identity)
                shell('input','keyevent','KEYCODE_HOME');time.sleep(1);stop()
            # Let the actual baseline archive its final checkpoint through its
            # normal Home-first startup before comparing the one-time archive move.
            launch(identities[0]);screenshot('baseline-home');stop()
            before=archived_json();write_report(a.output/'baseline-records.json',before)
            old_files={key:read(sessions+'/games/'+key+'.json') for key in before}
            old_active=read(sessions+'/active.json');old_prefs=read(prefs);check_preferences()
            stage('Performing signed in-place update without clearing data')
            cmd('install','--no-incremental','-r',signed[1],timeout=180)
            require(shell('stat','-c','%u',app).decode().strip()==uid,'App UID changed')
            require(all(read(sessions+'/games/'+key+'.json')==raw for key,raw in old_files.items()),'Update altered files before launch')
            require(read(sessions+'/active.json')==old_active and read(prefs)==old_prefs,'Update changed active game/settings before launch')
            cmd('logcat','-c');launch(identities[1]);screenshot('candidate-home');shell('input','keyevent','KEYCODE_HOME');time.sleep(1);stop()
            migrated=database('migrated');count=check_rows(before,migrated);check_preferences()
            require(all(not exists(sessions+'/games/'+key+'.json') for key in before),'Migrated legacy files remain unexpectedly')
            stage('Opening migrated unfinished game and saved analysis')
            for identity,elo in [('unfinished',700),('analysed',900),('checkmate',800)]:
                launch(identities[1]);root=open_game(elo);(a.output/(identity+'-ui.xml')).write_bytes(ET.tostring(root));screenshot('candidate-'+identity)
                shell('input','keyevent','KEYCODE_HOME');time.sleep(1);stop()
            reopened=database('reopened')
            for identity in before:check_game(before[identity],reopened[identity])
            require(reopened['stable28-unopened']==migrated['stable28-unopened'],'Unopened archive changed')
            stage('Verifying restart and settings persistence')
            launch(identities[1]);open_game(700);shell('input','keyevent','KEYCODE_HOME');time.sleep(1);stop()
            restarted=database('restarted')
            for identity in before:check_game(before[identity],restarted[identity])
            settings=check_preferences();write_report(a.output/'settings.json',settings)
            logs=cmd('logcat','-d','-v','threadtime');(a.output/'logcat.log').write_bytes(logs)
            require(b'FATAL EXCEPTION' not in logs and b'Unhandled Exception' not in logs,'Unhandled crash in isolated test log')
            report.update(status='passed',migrated_games=count,uid_preserved=True,files_unchanged_before_first_launch=True,full_migrated_payloads_equal=True,settings_preserved=settings,unfinished_game_opened=True,saved_analysis_opened=True,checkmate_opened=True,restart_preserved=True,unopened_game_preserved=True,signing='same temporary test certificate for both APK copies')
    except Exception as error:
        report.update(status='failed',error=str(error))
        if touched:
            try:screenshot('failure');(a.output/'failure-ui.xml').write_bytes(snapshot());(a.output/'logcat.log').write_bytes(cmd('logcat','-d','-v','threadtime'))
            except Exception as diagnostic:report['diagnostic_error']=str(diagnostic)
    finally:
        if touched:
            try:stop()
            except Exception:pass
        write_report(a.output/'result.json',report)
    print(json.dumps(report,indent=2),flush=True)
    if report['status']!='passed':raise SystemExit(1)


if __name__=='__main__':main()
