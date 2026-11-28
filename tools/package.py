#!/usr/bin/env python3
"""Build gm48.yymps (the package) and gm48-for-gamemaker-example.yyz (the example project).

Usage: python3 tools/package.py /path/to/ProjectTool

Refuses to package while gm48_game holds a Game ID, Client ID or address of your own, and checks both
archives before it reports success.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROJECT_NAME = 'gm48-for-gamemaker.yyp'
DIST = ROOT / 'dist'
PACKAGE = DIST / 'gm48.yymps'
EXAMPLE = DIST / 'gm48-for-gamemaker-example.yyz'

PACKAGE_RESOURCES = {
    'obj_gm48', 'gm48_config', 'gm48_settings', 'gm48_api', 'gm48_core', 'gm48_util', 'gm48_leaderboards',
    'gm48_achievements', 'gm48_relay_protocol', 'gm48_relay', 'gm48_multiplayer',
    'gm48_ui', 'gm48_ui_layout', 'gm48_ui_theme', 'gm48_ui_draw', 'fnt_gm48', 'fnt_gm48_body',
}
# The screens' fonts and pictures travel with the package as included files.
# The fonts are SDF font assets made from Montserrat (tools/make_sdf_font.py), so only the
# licence travels as a file.
SCREEN_FILES = ('OFL-Montserrat.txt', 'gm48-logo-navbar.png', 'gm48-icon-256x256.png')
PACKAGE_FILES = {'gm48-README.txt', 'GM48-LICENSE.txt', *SCREEN_FILES}
NOT_IN_PACKAGE = ('gm48_game', 'rm_', 'obj_example', 'obj_test_runner', 'obj_relay_test', 'gm48_test_', 'example_', '.ttf')
EXAMPLE_ROOMS = {'rm_start', 'rm_leaderboard', 'rm_achievements', 'rm_multiplayer'}


def load_json(path):
    return json.loads(re.sub(r',\s*([}\]])', r'\1', path.read_text()))


def version():
    match = re.search(r'#macro GM48_VERSION "([^"]+)"', (ROOT / 'scripts/gm48_core/gm48_core.gml').read_text())
    if not match:
        raise SystemExit('GM48_VERSION not found in gm48_core.gml')
    return match.group(1)


# Each field of the clean placeholder, matched on its own line so a comment can't stand in for it.
CLEAN_GAME_FIELDS = {
    'game_id': r'0',
    'client_id': r'""',
    'base_url': r'"https://gm48\.net"',
}


def is_clean_game(text):
    """True when every field line of gm48_game holds the placeholder value, and each appears once."""
    for field, value in CLEAN_GAME_FIELDS.items():
        lines = re.findall(rf'^[ \t]*{field}[ \t]*:(.*)$', text, re.M)
        if len(lines) != 1 or not re.fullmatch(rf'[ \t]*{value}[ \t]*,?[ \t]*(//.*)?', lines[0]):
            return False
    return True


def check_clean_config():
    """gm48_game is the team's own script and never ships; its committed form is the placeholder."""
    game = (ROOT / 'scripts/gm48_game/gm48_game.gml').read_text()
    if not is_clean_game(game):
        raise SystemExit('Refusing to package: gm48_game has a Game ID, Client ID or address filled in.')
    return (ROOT / 'scripts/gm48_config/gm48_config.gml').read_text()


def build_package(tool, package_version):
    project = load_json(ROOT / PROJECT_NAME)
    with tempfile.TemporaryDirectory(prefix='gm48-package-') as directory:
        stage = Path(directory)
        project['resources'] = [r for r in project['resources'] if r['id']['name'] in PACKAGE_RESOURCES]
        if {r['id']['name'] for r in project['resources']} != PACKAGE_RESOURCES:
            raise SystemExit('A package resource is missing from the project.')
        project['RoomOrderNodes'] = []
        project['Folders'] = [f for f in project['Folders'] if f['name'] == 'gm48']
        project['IncludedFiles'] = [{
            '$GMIncludedFile': '', '%Name': name, 'CopyToMask': -1, 'filePath': 'datafiles', 'name': name,
            'resourceType': 'GMIncludedFile', 'resourceVersion': '2.0',
        } for name in sorted(PACKAGE_FILES)]
        for resource in project['resources']:
            relative = Path(resource['id']['path']).parent
            shutil.copytree(ROOT / relative, stage / relative)
        (stage / 'datafiles').mkdir()
        shutil.copy2(ROOT / 'README.md', stage / 'datafiles/gm48-README.txt')
        for name in SCREEN_FILES:
            shutil.copy2(ROOT / 'datafiles' / name, stage / 'datafiles' / name)
        shutil.copy2(ROOT / 'LICENSE', stage / 'datafiles/GM48-LICENSE.txt')
        shutil.copy2(ROOT / 'LICENSE', stage / 'LICENSE')
        (stage / PROJECT_NAME).write_text(json.dumps(project, indent=2) + '\n')
        PACKAGE.unlink(missing_ok=True)
        # ProjectTool can crash during parallel version conversion on one worker per core.
        environment = {**os.environ, 'DOTNET_PROCESSOR_COUNT': '1', 'DOTNET_EnableWriteXorExecute': '0'}
        command = [
            tool, 'EXPORT', f'SOURCE={stage / PROJECT_NAME}', f'DESTINATION={PACKAGE}',
            'PACKAGETYPE=Package', 'PACKAGENAME=gm48.net for GameMaker', 'PACKAGEID=gm48.gamemaker',
            f'PACKAGEVERSION={package_version}', f'ADDITIONALFILES={stage / "LICENSE"}',
        ]
        # ProjectTool sometimes aborts inside .NET on this Mac; a fresh try usually works.
        for attempt in range(1, 4):
            if subprocess.run(command, env=environment).returncode == 0 and PACKAGE.exists():
                return
            print(f'ProjectTool attempt {attempt} failed', file=sys.stderr)
        raise SystemExit('ProjectTool failed three times.')


def build_example():
    """The example is the project as a plain ZIP, without tests or build output."""
    EXAMPLE.unlink(missing_ok=True)
    skip_dirs = {'.git', 'dist', 'output', '.gmcache', 'tools', 'docs'}
    test_resources = {'rm_tests', 'rm_relay_test', 'rm_example_shots', 'obj_test_runner', 'obj_relay_test', 'obj_example_shots', 'gm48_relay_test_tickets'}
    project = load_json(ROOT / PROJECT_NAME)
    project['resources'] = [r for r in project['resources']
                            if r['id']['name'] not in test_resources and not r['id']['name'].startswith('gm48_test_')]
    project['RoomOrderNodes'] = [n for n in project['RoomOrderNodes'] if n['roomId']['name'] in EXAMPLE_ROOMS]
    project['Folders'] = [f for f in project['Folders'] if f['name'] != 'Tests']
    kept = {Path(r['id']['path']).parent.as_posix() for r in project['resources']}
    with zipfile.ZipFile(EXAMPLE, 'w', zipfile.ZIP_DEFLATED) as archive:
        archive.writestr(PROJECT_NAME, json.dumps(project, indent=2) + '\n')
        # Only files git tracks, so local settings or a saved gm48_auth.ini never ship.
        tracked = subprocess.run(['git', 'ls-files'], cwd=ROOT, check=True, capture_output=True, text=True).stdout.split('\n')
        for name in sorted(n for n in tracked if n):
            path = ROOT / name
            relative = Path(name)
            if not path.is_file() or relative.parts[0] in skip_dirs or relative.as_posix() == PROJECT_NAME:
                continue
            if relative.parts[0] in ('scripts', 'objects', 'rooms') and relative.parent.as_posix() not in kept:
                continue
            archive.write(path, relative.as_posix())


def check_archives(config, package_version):
    with zipfile.ZipFile(PACKAGE) as archive:
        entries = archive.namelist()
        for name in PACKAGE_RESOURCES | PACKAGE_FILES:
            assert any(name in entry for entry in entries), f'{name} is missing from the package'
        bad = [e for e in entries if any(marker in e for marker in NOT_IN_PACKAGE)]
        assert not bad, f'The package holds example or test files: {bad[:5]}'
        config_entry = next(e for e in entries if e.endswith('gm48_config.gml'))
        assert archive.read(config_entry).decode() == config, 'The packaged gm48_config differs from the clean source'
        assert package_version in archive.read('metadata.json').decode(), 'PACKAGEVERSION does not match GM48_VERSION'
        print(f'PASS {PACKAGE.name}: {len(entries)} entries, clean config, no example or test files')
    with zipfile.ZipFile(EXAMPLE) as archive:
        entries = archive.namelist()
        for room in EXAMPLE_ROOMS:
            assert any(f'rooms/{room}/' in e for e in entries), f'{room} is missing from the example'
        assert any(e.endswith('OFL-Montserrat.txt') for e in entries), 'The font licence is missing from the example'
        assert not any('gm48_test_' in e or 'rm_tests' in e for e in entries), 'The example holds test files'
        tracked = set(subprocess.run(['git', 'ls-files'], cwd=ROOT, check=True, capture_output=True, text=True).stdout.split('\n'))
        untracked = [e for e in entries if e not in tracked and e != PROJECT_NAME]
        assert not untracked, f'The example holds files git does not track: {untracked[:5]}'
        assert archive.read('scripts/gm48_config/gm48_config.gml').decode() == config, 'The example gm48_config is not clean'
        assert is_clean_game(archive.read('scripts/gm48_game/gm48_game.gml').decode()), 'The example gm48_game is not the clean placeholder'
        print(f'PASS {EXAMPLE.name}: {len(entries)} entries, every example room, font licence, no tests')


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    tool = str(Path(sys.argv[1]).resolve())
    config = check_clean_config()
    package_version = version()
    DIST.mkdir(exist_ok=True)
    build_package(tool, package_version)
    build_example()
    check_archives(config, package_version)


if __name__ == '__main__':
    main()
