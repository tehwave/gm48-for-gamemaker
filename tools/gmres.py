#!/usr/bin/env python3
"""Add GameMaker resources to gm48-for-gamemaker.yyp without opening the IDE.

Usage:
  tools/gmres.py folder <Name>
  tools/gmres.py script <name> [--folder Name]
  tools/gmres.py object <name> [--events create,step,...] [--persistent] [--visible] [--folder Name]
  tools/gmres.py room <name> [--instances obj_a,obj_b] [--folder Name]
  tools/gmres.py included <file in datafiles>
  tools/gmres.py remove <name>

Formats copy what GameMaker LTS 2026 itself writes. Write the .gml files yourself; none are created.
"""
import argparse
import copy
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROJECT = ROOT / 'gm48-for-gamemaker.yyp'

EVENTS = {
    'create': (0, 0, 'Create_0.gml'),
    'destroy': (1, 0, 'Destroy_0.gml'),
    'step': (3, 0, 'Step_0.gml'),
    'draw': (8, 0, 'Draw_0.gml'),
    'draw_gui': (8, 64, 'Draw_64.gml'),
    'draw_gui_begin': (8, 74, 'Draw_74.gml'),
    'draw_gui_end': (8, 75, 'Draw_75.gml'),
    'async_http': (7, 62, 'Other_62.gml'),
    'async_networking': (7, 68, 'Other_68.gml'),
    'cleanup': (12, 0, 'CleanUp_0.gml'),
}
EVENT_TYPE_NUMBERS = {(t, n): name for name, (t, n, _) in EVENTS.items()}


def load(path):
    return json.loads(re.sub(r',\s*([}\]])', r'\1', path.read_text()))


def save(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2) + '\n')


def parent_of(folder):
    if folder:
        return {'name': folder, 'path': f'folders/{folder}.yy'}
    return {'name': 'gm48-for-gamemaker', 'path': 'gm48-for-gamemaker.yyp'}


def register(project, name, path):
    project['resources'] = [r for r in project['resources'] if r['id']['name'] != name]
    project['resources'].append({'id': {'name': name, 'path': path}})
    project['resources'].sort(key=lambda r: r['id']['path'])


def add_folder(project, name):
    if not any(f['name'] == name for f in project['Folders']):
        project['Folders'].append({
            '$GMFolder': '', '%Name': name, 'folderPath': f'folders/{name}.yy', 'name': name,
            'resourceType': 'GMFolder', 'resourceVersion': '2.0',
        })


def add_script(project, name, folder):
    directory = ROOT / 'scripts' / name
    save(directory / f'{name}.yy', {
        '$GMScript': 'v1', '%Name': name, 'isCompatibility': False, 'isDnD': False, 'name': name,
        'parent': parent_of(folder), 'resourceType': 'GMScript', 'resourceVersion': '2.0',
    })
    register(project, name, f'scripts/{name}/{name}.yy')


def add_object(project, name, events, persistent, visible, folder):
    directory = ROOT / 'objects' / name
    event_list = []
    for event in events:
        event_type, event_num, filename = EVENTS[event]
        event_list.append({
            '$GMEvent': 'v1', '%Name': '', 'collisionObjectId': None, 'eventNum': event_num,
            'eventType': event_type, 'isDnD': False, 'name': '', 'resourceType': 'GMEvent',
            'resourceVersion': '2.0',
        })
    save(directory / f'{name}.yy', {
        '$GMObject': '', '%Name': name, 'eventList': event_list, 'managed': True, 'name': name,
        'overriddenProperties': [], 'parent': parent_of(folder), 'parentObjectId': None,
        'persistent': persistent, 'physicsAngularDamping': 0.1, 'physicsDensity': 0.5,
        'physicsFriction': 0.2, 'physicsGroup': 1, 'physicsKinematic': False,
        'physicsLinearDamping': 0.1, 'physicsObject': False, 'physicsRestitution': 0.1,
        'physicsSensor': False, 'physicsShape': 1, 'physicsShapePoints': [],
        'physicsStartAwake': True, 'properties': [], 'resourceType': 'GMObject',
        'resourceVersion': '2.0', 'solid': False, 'spriteId': None, 'spriteMaskId': None,
        'visible': visible,
    })
    register(project, name, f'objects/{name}/{name}.yy')


def add_room(project, name, instances, folder):
    room = copy.deepcopy(load(ROOT / 'tools' / 'room_template.yy'))
    room['%Name'] = room['name'] = name
    room['parent'] = parent_of(folder)
    room['roomSettings'].update({'Width': 1280, 'Height': 720})
    for view in room['views']:
        view.update({'wview': 1280, 'hview': 720, 'wport': 1280, 'hport': 720})
    path = f'rooms/{name}/{name}.yy'
    layer = next(layer for layer in room['layers'] if layer['resourceType'] == 'GMRInstanceLayer')
    layer['instances'] = []
    room['instanceCreationOrder'] = []
    for index, obj in enumerate(instances):
        instance = f'inst_{name}_{index}'.upper()[:32]
        layer['instances'].append({
            '$GMRInstance': 'v4', '%Name': instance, 'colour': 4294967295, 'frozen': False,
            'hasCreationCode': False, 'ignore': False, 'imageIndex': 0, 'imageSpeed': 1.0,
            'inheritCode': False, 'inheritedItemId': None, 'inheritItemSettings': False,
            'isDnd': False, 'name': instance,
            'objectId': {'name': obj, 'path': f'objects/{obj}/{obj}.yy'},
            'properties': [], 'resourceType': 'GMRInstance', 'resourceVersion': '2.0',
            'rotation': 0.0, 'scaleX': 1.0, 'scaleY': 1.0, 'x': 0.0, 'y': 0.0,
        })
        room['instanceCreationOrder'].append({'name': instance, 'path': path})
    save(ROOT / path, room)
    register(project, name, path)
    project['RoomOrderNodes'] = [n for n in project['RoomOrderNodes'] if n['roomId']['name'] != name]
    project['RoomOrderNodes'].append({'roomId': {'name': name, 'path': path}})


def add_included(project, name):
    if not (ROOT / 'datafiles' / name).exists():
        raise SystemExit(f'datafiles/{name} does not exist')
    project['IncludedFiles'] = [f for f in project['IncludedFiles'] if f['name'] != name]
    project['IncludedFiles'].append({
        '$GMIncludedFile': '', '%Name': name, 'CopyToMask': -1, 'filePath': 'datafiles', 'name': name,
        'resourceType': 'GMIncludedFile', 'resourceVersion': '2.0',
    })


def remove(project, name):
    project['resources'] = [r for r in project['resources'] if r['id']['name'] != name]
    project['RoomOrderNodes'] = [n for n in project['RoomOrderNodes'] if n['roomId']['name'] != name]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('kind', choices=['folder', 'script', 'object', 'room', 'included', 'remove'])
    parser.add_argument('name')
    parser.add_argument('--folder')
    parser.add_argument('--events', default='')
    parser.add_argument('--persistent', action='store_true')
    parser.add_argument('--visible', action='store_true')
    parser.add_argument('--instances', default='')
    args = parser.parse_args()

    project = load(PROJECT)
    if args.folder:
        add_folder(project, args.folder)
    if args.kind == 'folder':
        add_folder(project, args.name)
    elif args.kind == 'script':
        add_script(project, args.name, args.folder)
    elif args.kind == 'object':
        events = [e for e in args.events.split(',') if e]
        add_object(project, args.name, events, args.persistent, args.visible, args.folder)
    elif args.kind == 'room':
        add_room(project, args.name, [i for i in args.instances.split(',') if i], args.folder)
    elif args.kind == 'included':
        add_included(project, args.name)
    else:
        remove(project, args.name)
    save(PROJECT, project)


if __name__ == '__main__':
    main()
