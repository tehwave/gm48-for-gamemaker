#!/usr/bin/env python3
"""Move a room to the front of a project's room order: tools/set_first_room.py <yyp> <room>."""
import json
import re
import sys
from pathlib import Path

path, room = Path(sys.argv[1]), sys.argv[2]
project = json.loads(re.sub(r',\s*([}\]])', r'\1', path.read_text()))
nodes = project['RoomOrderNodes']
first = [n for n in nodes if n['roomId']['name'] == room]
if not first:
    raise SystemExit(f'No room named {room} in {path}')
project['RoomOrderNodes'] = first + [n for n in nodes if n['roomId']['name'] != room]
path.write_text(json.dumps(project, indent=2) + '\n')
