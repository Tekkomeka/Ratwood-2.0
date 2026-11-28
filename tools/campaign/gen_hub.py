#!/usr/bin/env python3
"""Generates the campaign map 'Hub': ONE z-level holding the hub and three test arenas.

Writes _maps/map_files/hub/hub.dmm (TGM format) and _maps/hub.json, then checks that every
type exists in the codebase and that every zone is fully walkable from its spawn spots.
Run:  python3 tools/campaign/gen_hub.py [--render]
"""
import os, re, sys, glob, json, random
from collections import deque

REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
rnd = random.Random(2024)
W, H = 120, 80

# ---- types ------------------------------------------------------------------
GRASS = '/turf/open/floor/rogue/grass'
DIRT = '/turf/open/floor/rogue/dirt'
ROAD = '/turf/open/floor/rogue/dirt/road'
COBBLE = '/turf/open/floor/rogue/cobble'
BLOCKS = '/turf/open/floor/rogue/blocks'
HEX = '/turf/open/floor/rogue/hexstone'
HERRING = '/turf/open/floor/rogue/herringbone'
MARBLE = '/turf/open/floor/rogue/churchmarble'
WOOD = '/turf/open/floor/rogue/wood'
CARPET_RED = '/turf/open/floor/carpet/red'
CARPET_BLK = '/turf/open/floor/carpet/royalblack'
CARPET_PUR = '/turf/open/floor/carpet/purple'
NATSTONE = '/turf/open/floor/rogue/naturalstone'
WATER_SH = '/turf/open/water/cleanshallow'
BEDROCK = '/turf/closed/mineral/rogue/bedrock'
WALL_EXT = '/turf/closed/wall/mineral/rogue/stonebrick'
WALL_INT = '/turf/closed/wall/mineral/rogue/decowood'
WALL_STONE = '/turf/closed/wall/mineral/rogue/stone'
A_OUT = '/area/rogue/outdoors/town'
A_ROCK = '/area/rogue/under/cave'

DOOR = '/obj/structure/mineral_door/wood'
TREE = '/obj/structure/flora/roguetree'
BUSH = '/obj/structure/flora/roguegrass/bush'
TUFT = '/obj/structure/flora/roguegrass'
FLOWERS = ['/obj/structure/flora/ausbushes/ppflowers', '/obj/structure/flora/ausbushes/brflowers',
           '/obj/structure/flora/ausbushes/ywflowers', '/obj/structure/flora/ausbushes/lavendergrass']
ROCK = '/obj/structure/roguerock'
STATUE_K = '/obj/structure/fluff/statue/knight'
STATUE_S = '/obj/structure/fluff/statue/small'
STAND = '/obj/structure/fluff/statue/small/route_stand'
BENCH = '/obj/structure/chair/bench'
TABLE = '/obj/structure/table/wood'
TABLE_F = '/obj/structure/table/wood/fancy/black'
CHAIR = '/obj/structure/chair/wood/rogue/fancy'
STOOL = '/obj/structure/chair/stool/rogue'
BED = '/obj/structure/bed/rogue/inn/wool'
BED2 = '/obj/structure/bed/rogue/inn/wooldouble'
CHEST = '/obj/structure/closet/crate/chest'
CHEST_F = '/obj/structure/closet/crate/chest/neu_fancy'
WARDROBE = '/obj/structure/closet/crate/roguecloset'
RACK = '/obj/structure/rack/rogue/shelf'
BOOKCASE = '/obj/structure/bookcase/random'
CANDLE = '/obj/machinery/light/rogue/candle'
CHAND = '/obj/machinery/light/rogue/chand'
FIREBOWL = '/obj/machinery/light/rogue/firebowl{climbable = 0}'
LAMP = '/obj/machinery/light/rogue/lanternpost'
TORCH_N = '/obj/machinery/light/rogue/torchholder/c'
TORCH_E = '/obj/machinery/light/rogue/torchholder/r'
TORCH_W = '/obj/machinery/light/rogue/torchholder/l'
LATEJOIN = '/obj/effect/landmark/latejoin'
NEWPLAYER = '/obj/effect/landmark/start/new_player'
OBSERVER = '/obj/effect/landmark/observer_start'
SPOT = '/obj/effect/landmark/campaign'

DENSE = ('/obj/structure/table', '/obj/structure/bookcase', '/obj/structure/closet', '/obj/structure/rack',
         '/obj/structure/flora/roguetree', '/obj/structure/fluff/statue', '/obj/structure/roguerock',
         '/obj/structure/bed', '/obj/machinery/light/rogue/firebowl', '/obj/machinery/light/rogue/lanternpost')
BLOCKING = (WALL_EXT, WALL_INT, WALL_STONE, BEDROCK)

class Tile:
    __slots__ = ('turf', 'area', 'objs')
    def __init__(self):
        self.turf, self.area, self.objs = BEDROCK, A_ROCK, []

grid = {(x, y): Tile() for x in range(1, W + 1) for y in range(1, H + 1)}
def T(x, y): return grid[(x, y)]
def setfloor(x, y, turf, area=A_OUT):
    t = T(x, y); t.turf = turf; t.area = area; t.objs = []
def put(x, y, obj, **kw):
    if kw: obj += '{' + '; '.join(f'{k} = {v}' for k, v in kw.items()) + '}'
    T(x, y).objs.append(obj)
def rect(x1, y1, x2, y2, turf, area=A_OUT):
    for x in range(x1, x2 + 1):
        for y in range(y1, y2 + 1): setfloor(x, y, turf, area)
def passable(x, y):
    t = T(x, y)
    if t.turf in BLOCKING: return False
    return not any(o.split('{')[0].startswith(DENSE) for o in t.objs)
def spot(x, y, zone, kind, slot=0):
    put(x, y, SPOT, zone_id=f'"{zone}"', kind=f'"{kind}"', slot=slot)

# ============================================================================
# HUB: 28x28 footprint at (HX,HY): hall (south), three rooms (north), stand in the middle
# ============================================================================
HX, HY, HS = 10, 10, 28
def hg(lx, ly): return HX + lx, HY + ly
for lx in range(HS):
    for ly in range(HS):
        ext = lx in (0, HS - 1) or ly in (0, HS - 1)
        setfloor(*hg(lx, ly), WALL_EXT if ext else WALL_INT)
# hall
for lx in range(1, 27):
    for ly in range(1, 19):
        setfloor(*hg(lx, ly), HEX if (lx + ly) % 2 == 0 else BLOCKS)
# cross carpet through the middle and around the stand
for lx in range(11, 16):
    for ly in range(1, 19): setfloor(*hg(lx, ly), CARPET_RED)
for lx in range(1, 27):
    for ly in range(8, 11): setfloor(*hg(lx, ly), CARPET_RED)
# rooms
rooms = [(1, 8), (10, 17), (19, 26)]
for i, (rx1, rx2) in enumerate(rooms, 1):
    for lx in range(rx1, rx2 + 1):
        for ly in range(20, 27):
            setfloor(*hg(lx, ly), WOOD)
    # doorway on the wall line y=19 in the middle of the room
    dx = (rx1 + rx2) // 2
    setfloor(*hg(dx, 19), WOOD); put(*hg(dx, 19), DOOR)
    # rug, bed, chest, table, wardrobe
    for lx in range(rx1 + 2, rx2 - 1):
        for ly in range(21, 24): setfloor(*hg(lx, ly), CARPET_PUR)
    put(*hg(rx1 + 1, 26), BED2)
    put(*hg(rx2 - 1, 26), WARDROBE)
    put(*hg(rx2, 21), CHEST_F)
    put(*hg(rx1, 21), TABLE); put(*hg(rx1, 22), STOOL)
    put(*hg(rx1, 23), CANDLE)
    put(*hg(rx1 + 3, 26), CANDLE) if False else None
    put(*hg(dx, 25), TORCH_N) if False else None
    spot(*hg(dx, 21), 'hub', 'player_slot', i)
# braziers, lamps, statues in the hall
for (lx, ly) in [(2, 2), (25, 2), (2, 17), (25, 17), (9, 4), (17, 4)]:
    put(*hg(lx, ly), FIREBOWL)
for (lx, ly) in [(5, 18), (21, 18)]:
    put(*hg(lx, ly), STATUE_K)
for (lx, ly) in [(3, 13), (23, 13)]:
    put(*hg(lx, ly), BENCH)
# the route stand in the centre, with the three return spots around it
put(*hg(13, 9), STAND)
for i, (lx, ly) in enumerate([(11, 6), (13, 6), (15, 6)], 1):
    spot(*hg(lx, ly), 'hub', 'return_spot', i)
# shop corners (stalls only: tables and shelves; the shops themselves come later)
for base in (3, 18):
    for k in range(3):
        put(*hg(base + k * 2, 3), TABLE)
        put(*hg(base + k * 2, 5), STOOL)
    put(*hg(base, 1), RACK); put(*hg(base + 2, 1), RACK); put(*hg(base + 4, 1), RACK)
# the lobby / safety landmarks live in the hall too
put(*hg(13, 3), LATEJOIN)
put(*hg(13, 2), OBSERVER)
put(*hg(1, 18), NEWPLAYER)

# ============================================================================
# ARENAS: 25x25 interior, wall ring, themed
# ============================================================================
ARENA = 25
def build_arena(ax, ay, zone, theme):
    size = ARENA + 2
    floor_for = {'forest': GRASS, 'dungeon': BLOCKS, 'ruins': DIRT}[theme]
    for lx in range(size):
        for ly in range(size):
            x, y = ax + lx, ay + ly
            ext = lx in (0, size - 1) or ly in (0, size - 1)
            if ext:
                setfloor(x, y, WALL_STONE if theme != 'forest' else WALL_EXT)
            else:
                setfloor(x, y, floor_for)
    cx = ax + size // 2
    pspots = [(cx - 2, ay + 3), (cx, ay + 3), (cx + 2, ay + 3)]
    keep_clear = {(px + dx, py + dy) for (px, py) in pspots for dx in range(-3, 4) for dy in range(-3, 4)}
    inner = [(x, y) for x in range(ax + 1, ax + size - 1) for y in range(ay + 1, ay + size - 1)]
    # decorations
    for (x, y) in inner:
        if (x, y) in keep_clear: continue
        r = rnd.random()
        if theme == 'forest':
            if r < 0.045 and not any(abs(x - ox) < 3 and abs(y - oy) < 3 for (ox, oy) in trees): trees.append((x, y)); put(x, y, TREE)
            elif r < 0.08: put(x, y, BUSH)
            elif r < 0.20: put(x, y, rnd.choice(FLOWERS + [TUFT, TUFT]))
            elif r < 0.215: put(x, y, ROCK)
        elif theme == 'dungeon':
            if r < 0.03: setfloor(x, y, WALL_INT)           # pillar
            elif r < 0.04: put(x, y, STATUE_S)
            elif r < 0.07: setfloor(x, y, COBBLE)
        else:
            if r < 0.04: put(x, y, ROCK)
            elif r < 0.07: setfloor(x, y, ROAD)
            elif r < 0.09: setfloor(x, y, NATSTONE)
    if theme == 'forest':
        # a small pond in the north-west
        for x in range(ax + 4, ax + 9):
            for y in range(ay + 16, ay + 21):
                if (x - (ax + 6)) ** 2 + (y - (ay + 18)) ** 2 <= 5:
                    setfloor(x, y, WATER_SH)
    if theme == 'ruins':
        for (sx, sy, horizontal) in [(ax + 6, ay + 9, True), (ax + 17, ay + 13, False), (ax + 10, ay + 19, True), (ax + 19, ay + 6, False)]:
            for k in range(4):
                x, y = (sx + k, sy) if horizontal else (sx, sy + k)
                if (x, y) not in keep_clear: setfloor(x, y, WALL_STONE)
    # braziers in the four corners + two on the sides
    for (x, y) in [(ax + 2, ay + 2), (ax + size - 3, ay + 2), (ax + 2, ay + size - 3), (ax + size - 3, ay + size - 3), (ax + 2, ay + 12), (ax + size - 3, ay + 12)]:
        if (x, y) not in keep_clear or True:
            setfloor(x, y, floor_for); put(x, y, FIREBOWL)
    # clear the player spawn area completely
    for (px, py) in pspots:
        t = T(px, py); t.objs = []
        setfloor(px, py, floor_for)
    # make sure everything walkable is reachable: fill unreachable pockets
    start = pspots[1]
    seen = {start}; q = deque([start])
    while q:
        x, y = q.popleft()
        for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if n not in seen and passable(*n):
                seen.add(n); q.append(n)
    for (x, y) in inner:
        if passable(x, y) and (x, y) not in seen:
            put(x, y, ROCK)
    for i, (px, py) in enumerate(pspots, 1):
        spot(px, py, zone, 'player_slot', i)
    # monster spots: reachable, free tiles, far from the players
    free = [(x, y) for (x, y) in inner if (x, y) in seen and not T(x, y).objs and abs(x - cx) + abs(y - (ay + 3)) > 9]
    rnd.shuffle(free)
    for (x, y) in free[:14]:
        spot(x, y, zone, 'mob_spot', 0)
    return pspots, seen

trees = []
build_arena(50, 10, 'arena_forest', 'forest')
build_arena(80, 10, 'arena_dungeon', 'dungeon')
build_arena(50, 45, 'arena_ruins', 'ruins')

# ============================================================================
# Validation
# ============================================================================
def known_types():
    known = set()
    for f in glob.glob(REPO + '/_maps/map_files/**/*.dmm', recursive=True):
        known.update(re.findall(r'(/(?:turf|obj|area|mob)/[A-Za-z0-9_/]+)', open(f, errors='replace').read()))
    for f in glob.glob(REPO + '/code/**/*.dm', recursive=True) + glob.glob(REPO + '/modular*/**/*.dm', recursive=True):
        for line in open(f, errors='replace'):
            m = re.match(r'^(/(?:turf|obj|area|mob)/[A-Za-z0-9_/]+)\s*(?:$|[({/])', line.rstrip('\n'))
            if m: known.add(m.group(1))
    return known
used = set()
for t in grid.values():
    used.add(t.turf); used.add(t.area)
    for o in t.objs: used.add(o.split('{')[0])
missing = sorted(u for u in used if u not in known_types())
print('types used:', len(used), 'missing:', missing)

def reach_from(start):
    seen = {start}; q = deque([start])
    while q:
        x, y = q.popleft()
        for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if n not in seen and 1 <= n[0] <= W and 1 <= n[1] <= H and passable(*n):
                seen.add(n); q.append(n)
    return seen
# hub: from the middle of the hall every room slot, return spot and the stand's surroundings
hub_seen = reach_from(hg(13, 3))
bad = []
for i in (1, 2, 3):
    for lx_ly in [(((rooms[i - 1][0] + rooms[i - 1][1]) // 2), 21)]:
        if hg(*lx_ly) not in hub_seen: bad.append(f'room {i}')
for i, (lx, ly) in enumerate([(11, 6), (13, 6), (15, 6)], 1):
    if hg(lx, ly) not in hub_seen: bad.append(f'return {i}')
print('hub unreachable:', bad)
# arenas: spawn spots and mob spots all in one walkable area
for zone, ax, ay in (('arena_forest', 50, 10), ('arena_dungeon', 80, 10), ('arena_ruins', 50, 45)):
    cx = ax + (ARENA + 2) // 2
    seen = reach_from((cx, ay + 3))
    floor_total = sum(1 for x in range(ax + 1, ax + ARENA + 1) for y in range(ay + 1, ay + ARENA + 1) if passable(x, y))
    inside = sum(1 for (x, y) in seen if ax < x < ax + ARENA + 1 and ay < y < ay + ARENA + 1)
    print(zone, 'walkable', floor_total, 'reachable from spawn', inside)

# ============================================================================
# Write TGM map (one z-level) + json
# ============================================================================
alphabet = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ'
keys, defs = {}, []
def keyfor(t):
    sig = (tuple(t.objs), t.turf, t.area)
    if sig not in keys:
        n = len(keys); keys[sig] = alphabet[n // 52] + alphabet[n % 52]; defs.append((keys[sig], sig))
    return keys[sig]
def tgm_member(entry):
    if '{' not in entry: return [entry + ',']
    path, rest = entry.split('{', 1)
    edits = [e.strip() for e in rest.rstrip('}').split(';') if e.strip()]
    lines = [path + '{']
    for i, e in enumerate(edits): lines.append('\t' + e + (';' if i < len(edits) - 1 else ''))
    lines.append('\t},')
    return lines
cols = {x: [keyfor(T(x, y)) for y in range(H, 0, -1)] for x in range(1, W + 1)}
assert len(keys) <= 52 * 52
out = ['//MAP CONVERTED BY dmm2tgm.py THIS HEADER COMMENT PREVENTS RECONVERSION, DO NOT REMOVE']
for k, (objs, turf, area) in defs:
    lines = []
    for o in objs: lines += tgm_member(o)
    lines += [turf + ',', area + ')']
    out.append('"%s" = (\n%s' % (k, '\n'.join(lines)))
for x in range(1, W + 1):
    out.append('(%d,1,1) = {"\n%s\n"}' % (x, '\n'.join(cols[x])))
os.makedirs(REPO + '/_maps/map_files/hub', exist_ok=True)
open(REPO + '/_maps/map_files/hub/hub.dmm', 'w').write('\n'.join(out) + '\n')
json.dump({
    "map_name": "Hub", "map_path": "map_files/hub", "map_file": ["hub.dmm"],
    "traits": [{"Name": "Hub"}], "other_z": [], "minetype": None,
    "space_empty_levels": 0, "space_ruin_levels": 0,
    "shuttles": {"cargo": "cargo_rogue", "ferry": "ferry_base", "whiteship": "whiteship_box", "emergency": "emergency_rogue"},
}, open(REPO + '/_maps/hub.json', 'w'), indent='\t')
open(REPO + '/_maps/hub.json', 'a').write('\n')
print('tile definitions:', len(keys), '| map size', W, 'x', H)

if '--render' in sys.argv:
    from PIL import Image
    col = {GRASS: (70,130,60), DIRT: (130,100,60), ROAD: (150,120,80), COBBLE: (150,150,150), BLOCKS: (175,175,170),
           HEX: (190,190,185), HERRING: (165,140,110), MARBLE: (230,230,235), WOOD: (150,100,55),
           CARPET_RED: (160,30,40), CARPET_BLK: (40,40,70), CARPET_PUR: (110,50,130), NATSTONE: (110,110,110),
           WATER_SH: (90,160,210), BEDROCK: (25,22,22), WALL_EXT: (90,90,95), WALL_INT: (110,80,50), WALL_STONE: (70,70,75)}
    sc = 8
    im = Image.new('RGB', (W * sc, H * sc)); px = im.load()
    for (x, y), t in grid.items():
        c = col.get(t.turf, (255, 0, 255))
        for o in t.objs:
            b = o.split('{')[0]
            if b == SPOT: c = (255, 255, 0)
            elif b.startswith('/obj/structure/mineral_door'): c = (210, 140, 40)
            elif b.startswith('/obj/structure/flora/roguetree'): c = (10, 70, 20)
            elif b.startswith('/obj/structure/flora'): c = (230, 120, 200)
            elif b.startswith('/obj/machinery/light/rogue/firebowl'): c = (255, 120, 0)
            elif b.startswith('/obj/effect/landmark'): c = (255, 255, 255)
            elif b.startswith(DENSE): c = (60, 40, 20)
        for dx in range(sc):
            for dy in range(sc): px[(x - 1) * sc + dx, (H - y) * sc + dy] = c
    im.save('/home/claude/preview_hub.png'); print('rendered')
