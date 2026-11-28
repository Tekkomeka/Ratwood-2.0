#!/usr/bin/env python3
"""Generates the 'Noble Manor' campaign map: 4 z-levels (cellar, ground+garden, 2nd floor, 3rd floor)."""
import random, re, os, sys, glob, json, math
from collections import deque

REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
rnd = random.Random(1337)

W, H, Z = 96, 120, 4          # map size; z1=cellar z2=ground z3=2nd floor z4=3rd floor
MX, MY = 25, 46               # manor footprint origin (global x,y of local 0,0)
MS = 48                       # manor footprint size (local 0..47)
N_, S_, E_, W_ = 1, 2, 4, 8   # dirs

# ---- types -----------------------------------------------------------------
GRASS = '/turf/open/floor/rogue/grass'
DIRT = '/turf/open/floor/rogue/dirt'
ROAD = '/turf/open/floor/rogue/dirt/road'
COBBLE = '/turf/open/floor/rogue/cobble'
BLOCKS = '/turf/open/floor/rogue/blocks'
HEX = '/turf/open/floor/rogue/hexstone'
HERRING = '/turf/open/floor/rogue/herringbone'
TILE = '/turf/open/floor/rogue/tile'
MARBLE = '/turf/open/floor/rogue/churchmarble'
WOOD = '/turf/open/floor/rogue/wood'
WOODT = '/turf/open/floor/rogue/woodturned'
CARPET_RED = '/turf/open/floor/carpet/red'
CARPET_BLK = '/turf/open/floor/carpet/royalblack'
CARPET_PUR = '/turf/open/floor/carpet/purple'
ROOFTOP = '/turf/open/floor/rogue/rooftop'
NATSTONE = '/turf/open/floor/rogue/naturalstone'
WATER_SH = '/turf/open/water/cleanshallow'
WATER_POND = '/turf/open/water/pond'
WATER_BATH = '/turf/open/water/bath'
OPENSPACE = '/turf/open/transparent/openspace'
BEDROCK = '/turf/closed/mineral/rogue/bedrock'
WALL_EXT = '/turf/closed/wall/mineral/rogue/stonebrick'
WALL_INT = '/turf/closed/wall/mineral/rogue/decowood'
WALL_STONE = '/turf/closed/wall/mineral/rogue/stone'

A_GARDEN = '/area/rogue/outdoors/town'
A_HOUSE = '/area/rogue/indoors/town/manor'
A_ROOF = '/area/rogue/outdoors/town/roofs/keep'
A_ROCK = '/area/rogue/under/cave'

DOOR = '/obj/structure/mineral_door/wood/fancywood'
DOOR_PLAIN = '/obj/structure/mineral_door/wood'
DOOR_BARS = '/obj/structure/mineral_door/bars'
DOOR_VAULT = '/obj/structure/mineral_door/wood/donjon'
WINDOW = '/obj/structure/roguewindow'
BARS = '/obj/structure/bars'
BARS_GATE = '/obj/structure/bars/steel'
HEDGE = '/obj/structure/flora/roguegrass/bush/wall'
BUSH = '/obj/structure/flora/roguegrass/bush'
TUFT = '/obj/structure/flora/roguegrass'
TREE = '/obj/structure/flora/roguetree'
FLOWERS = ['/obj/structure/flora/ausbushes/ppflowers', '/obj/structure/flora/ausbushes/brflowers',
           '/obj/structure/flora/ausbushes/ywflowers', '/obj/structure/flora/ausbushes/lavendergrass']
HERBS = ['/obj/structure/flora/roguegrass/herb/rosa', '/obj/structure/flora/roguegrass/herb/salvia',
         '/obj/structure/flora/roguegrass/herb/random']
REEDS = '/obj/structure/flora/roguegrass/water/reeds'
LAMP = '/obj/machinery/light/rogue/lanternpost'
STATUE_K = '/obj/structure/fluff/statue/knight'
STATUE_S = '/obj/structure/fluff/statue/small'
GARGOYLE = '/obj/structure/fluff/statue/gargoyle'
FOUNTAIN = '/obj/structure/well/fountain'
BENCH = '/obj/structure/chair/bench'
STAIRS = '/obj/structure/stairs'
TABLE = '/obj/structure/table/wood'
TABLE_F = '/obj/structure/table/wood/fancy/black'
CHAIR = '/obj/structure/chair/wood/rogue/fancy'
STOOL = '/obj/structure/chair/stool/rogue'
THRONE = '/obj/structure/chair/wood/rogue/throne'
COUCH = '/obj/structure/chair/bench/couch'
BED = '/obj/structure/bed/rogue/inn/wool'
BED2 = '/obj/structure/bed/rogue/inn/wooldouble'
BEDHAY = '/obj/structure/bed/rogue/inn/hay'
BOOKCASE = '/obj/structure/bookcase/random'
WARDROBE = '/obj/structure/closet/crate/roguecloset'
DRAWER = '/obj/structure/closet/crate/drawer'
CHEST = '/obj/structure/closet/crate/chest'
CHEST_F = '/obj/structure/closet/crate/chest/neu_fancy'
RACK = '/obj/structure/rack/rogue/shelf'
KEG = '/obj/structure/fermentation_keg'
FIREPLACE = '/obj/machinery/light/rogue/campfire/fireplace'
HEARTH = '/obj/machinery/light/rogue/hearth'
OVEN = '/obj/machinery/light/rogue/oven/south'
CHAND = '/obj/machinery/light/rogue/chand'
CANDLE = '/obj/machinery/light/rogue/candle'
TORCH_N = '/obj/machinery/light/rogue/torchholder/c'   # mounted on the wall to the north
TORCH_E = '/obj/machinery/light/rogue/torchholder/r'   # mounted on the wall to the east
TORCH_W = '/obj/machinery/light/rogue/torchholder/l'   # mounted on the wall to the west
PAINTING = '/obj/structure/fluff/walldeco/bigpainting'
PAINTING2 = '/obj/structure/fluff/walldeco/rpainting/forest'
PAINTING3 = '/obj/structure/fluff/walldeco/bigpainting/lake'
MIRROR = '/obj/structure/mirror/fancy'
CLOCK = '/obj/structure/fluff/wallclock'
GLOBE = '/obj/structure/globe'
TELESCOPE = '/obj/structure/telescope'
TROPHY = '/obj/structure/rogue/trophy/deer'
BEARPELT = '/obj/structure/bearpelt'
COFFIN = '/obj/structure/closet/crate/coffin'
TOILET = '/obj/structure/toilet'
ROCK = '/obj/structure/roguerock'
PILLOW = '/obj/structure/fluff/pillow/magenta'
CURTAIN = '/obj/structure/curtain/red'
LATEJOIN = '/obj/effect/landmark/latejoin'
NEWPLAYER = '/obj/effect/landmark/start/new_player'
OBSERVER = '/obj/effect/landmark/observer_start'

DENSE_PREFIXES = ('/obj/structure/table', '/obj/structure/bookcase', '/obj/structure/closet', '/obj/structure/rack',
                  '/obj/structure/bars', '/obj/structure/roguewindow', '/obj/structure/flora/roguegrass/bush/wall',
                  '/obj/structure/flora/roguetree', '/obj/structure/fluff/statue', '/obj/structure/fermentation_keg',
                  '/obj/machinery/light/rogue/hearth', '/obj/machinery/light/rogue/oven', '/obj/structure/well',
                  '/obj/machinery/light/rogue/campfire/fireplace', '/obj/structure/bed', '/obj/structure/roguerock',
                  '/obj/structure/globe', '/obj/structure/telescope', '/obj/structure/toilet',
                  '/obj/structure/chair/bench/couch', '/obj/machinery/light/rogue/lanternpost')
BLOCKING_TURF = (WALL_EXT, WALL_INT, WALL_STONE, BEDROCK, OPENSPACE)

class Tile:
    __slots__ = ('turf', 'area', 'objs')
    def __init__(self, turf=BEDROCK, area=A_ROCK):
        self.turf, self.area, self.objs = turf, area, []

grid = [{(x, y): Tile() for x in range(1, W + 1) for y in range(1, H + 1)} for _ in range(Z)]
links = []     # stair links: ((x,y,z),(x,y,z))

def T(z, x, y):
    return grid[z - 1][(x, y)]

def setfloor(z, x, y, turf, area):
    t = T(z, x, y); t.turf = turf; t.area = area; t.objs = []

def put(z, x, y, obj, **kw):
    if kw:
        obj = obj + '{' + '; '.join(f'{k} = {v}' for k, v in kw.items()) + '}'
    T(z, x, y).objs.append(obj)

def rectf(z, x1, y1, x2, y2, turf, area):
    for x in range(x1, x2 + 1):
        for y in range(y1, y2 + 1):
            setfloor(z, x, y, turf, area)

# manor-local helpers -----------------------------------------------------------
def G(lx, ly): return MX + lx, MY + ly
def lput(z, lx, ly, obj, **kw): put(z, *G(lx, ly), obj, **kw)
def lfloor(z, lx, ly, turf, area=A_HOUSE): setfloor(z, *G(lx, ly), turf, area)
def lrect(z, x1, y1, x2, y2, turf, area=A_HOUSE):
    for lx in range(x1, x2 + 1):
        for ly in range(y1, y2 + 1):
            lfloor(z, lx, ly, turf, area)
def lis_floor(z, lx, ly):
    t = T(z, *G(lx, ly)); return t.turf not in BLOCKING_TURF and not any(o.startswith(DENSE_PREFIXES) for o in t.objs)

def ldoor(z, lx, ly, door=DOOR, floor=WOODT, double_dir=None):
    lfloor(z, lx, ly, floor); lput(z, lx, ly, door)
def larch(z, x1, y1, x2, y2, floor):
    lrect(z, x1, y1, x2, y2, floor)

# ============================================================================
# Z1 cellar base: bedrock everywhere; z2 garden; z3/z4: open air
# ============================================================================
for x in range(1, W + 1):
    for y in range(1, H + 1):
        setfloor(1, x, y, BEDROCK, A_ROCK)
        setfloor(2, x, y, GRASS, A_GARDEN)
        setfloor(3, x, y, OPENSPACE, A_GARDEN)
        setfloor(4, x, y, OPENSPACE, A_GARDEN)

# ============================================================================
# GARDEN (z2)
# ============================================================================
CX = 48   # path centre-ish: manor front door x=48,49
PATH_X1, PATH_X2 = 47, 50

def road(x1, y1, x2, y2, turf=COBBLE):
    rectf(2, x1, y1, x2, y2, turf, A_GARDEN)

# main path from gate to manor
road(PATH_X1, 2, PATH_X2, MY - 1)
# porch
road(44, MY - 2, 53, MY - 1, BLOCKS)
road(MX + 8, MY - 4, MX + 8 + 0, MY - 4)  # no-op keeps helper used

# fountain plaza (front garden)
PX, PY, PR = 48.5, 26, 7
for x in range(1, W + 1):
    for y in range(1, 46):
        d = math.hypot(x - PX, y - PY)
        if d <= PR:
            setfloor(2, x, y, HEX if d > 3.2 else BLOCKS, A_GARDEN)
put(2, 48, 26, FOUNTAIN)
for (dx, dy) in [(-5, 0), (5, 0), (0, 5), (0, -5)]:
    put(2, 48 + dx + (1 if dx > 0 else 0), 26 + dy, STATUE_S)
for (dx, dy) in [(-4, -4), (5, -4), (-4, 4), (5, 4)]:
    put(2, 48 + dx, 26 + dy, BENCH)
# side paths from plaza to east/west gardens
road(10, 25, 40, 27, COBBLE)
road(57, 25, 86, 27, COBBLE)
# re-lay plaza on top so the circle stays clean
for x in range(1, W + 1):
    for y in range(1, 46):
        d = math.hypot(x - PX, y - PY)
        if d <= PR:
            setfloor(2, x, y, HEX if d > 3.2 else BLOCKS, A_GARDEN)
put(2, 48, 26, FOUNTAIN)
for (dx, dy) in [(-5, 0), (5, 0), (0, 5), (0, -5)]:
    put(2, 48 + dx + (1 if dx > 0 else 0), 26 + dy, STATUE_S)
for (dx, dy) in [(-4, -4), (5, -4), (-4, 4), (5, 4)]:
    put(2, 48 + dx, 26 + dy, BENCH)

# parterres (formal flower beds with hedge border)
def parterre(x0, y0, size=9, flower_set=None):
    flower_set = flower_set or FLOWERS
    for x in range(x0, x0 + size):
        for y in range(y0, y0 + size):
            edge = x in (x0, x0 + size - 1) or y in (y0, y0 + size - 1)
            t = T(2, x, y)
            if edge:
                gap = (x == x0 + size // 2) or (y == y0 + size // 2)
                if gap:
                    t.turf = DIRT
                else:
                    t.objs.append(HEDGE)
            else:
                t.turf = DIRT if (x + y) % 2 == 0 else GRASS
                t.objs.append(rnd.choice(flower_set))
    cx, cy = x0 + size // 2, y0 + size // 2
    T(2, cx, cy).objs = [STATUE_S] if size >= 9 else [BENCH]
for (x0, y0) in [(26, 4), (37, 4), (26, 34), (37, 34), (53, 4), (64, 4), (53, 34), (64, 34)]:
    if y0 + 9 <= MY - 3:
        parterre(x0, y0)
# rose garden east of manor
for (x0, y0) in [(76, 50), (76, 62), (76, 74)]:
    parterre(x0, y0, 9, HERBS + FLOWERS[:2])
# gazebo east
road(60 + 14, 82, 60 + 14 + 0, 82)
rectf(2, 78, 86, 86, 92, BLOCKS, A_GARDEN)
for (gx, gy) in [(78, 86), (86, 86), (78, 92), (86, 92)]:
    setfloor(2, gx, gy, WALL_EXT, A_GARDEN)
put(2, 82, 89, TABLE); put(2, 81, 89, BENCH); put(2, 83, 89, BENCH)
put(2, 82, 87, CANDLE)

# orchard west (trees on a grid), with dirt paths
road(12, 4, 13, 118, ROAD)
road(4, 60, 24, 61, ROAD)
for x in range(5, 24, 5):
    for y in range(6, 94, 6):
        if abs(x - 12) < 3 and True:
            continue
        if T(2, x, y).turf == GRASS and not T(2, x, y).objs:
            put(2, x, y, TREE)
for y in range(8, 90, 12):
    put(2, 11, y, BENCH)

# terrace behind manor + path to maze/pond
road(20, MY + MS, 78, MY + MS + 2, BLOCKS)
road(PATH_X1, MY + MS + 3, PATH_X2, MY + MS + 6, COBBLE)

# --- hedge maze (north-west) -------------------------------------------------
MZ_X0, MZ_Y0, MZ_X1, MZ_Y1 = 5, 99, 63, 117    # odd sizes: 59 x 19
mw, mh = (MZ_X1 - MZ_X0) // 2, (MZ_Y1 - MZ_Y0) // 2     # cell counts
cells = {}
for cx_ in range(mw):
    for cy_ in range(mh):
        cells[(cx_, cy_)] = False
walls_open = set()
stack = [(mw // 2, 0)]
cells[stack[0]] = True
while stack:
    c = stack[-1]
    nbrs = [(c[0] + dx, c[1] + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
            if (c[0] + dx, c[1] + dy) in cells and not cells[(c[0] + dx, c[1] + dy)]]
    if not nbrs:
        stack.pop(); continue
    n = rnd.choice(nbrs)
    cells[n] = True
    walls_open.add((c, n)); walls_open.add((n, c))
    stack.append(n)
# fill all with hedge, carve cells and passages
for x in range(MZ_X0, MZ_X1 + 1):
    for y in range(MZ_Y0, MZ_Y1 + 1):
        setfloor(2, x, y, GRASS, A_GARDEN)
        put(2, x, y, HEDGE)
def mx_(cx_): return MZ_X0 + 1 + cx_ * 2
def my_(cy_): return MZ_Y0 + 1 + cy_ * 2
for (cx_, cy_) in cells:
    T(2, mx_(cx_), my_(cy_)).objs = []
for (a, b) in walls_open:
    if a < b:
        wx = (mx_(a[0]) + mx_(b[0])) // 2; wy = (my_(a[1]) + my_(b[1])) // 2
        T(2, wx, wy).objs = []
# a few loops (extra openings) so it is not a perfect tree
for _ in range(14):
    cx_ = rnd.randrange(1, mw - 1); cy_ = rnd.randrange(1, mh - 1)
    dx, dy = rnd.choice(((1, 0), (0, 1)))
    wx = mx_(cx_) + dx; wy = my_(cy_) + dy
    T(2, wx, wy).objs = []
# entrance in the south wall at start cell, centre goal
sx = mx_(mw // 2); T(2, sx, MZ_Y0).objs = []
gx, gy = mx_(mw // 2), my_(mh // 2)
for ddx in (-1, 0, 1):
    for ddy in (-1, 0, 1):
        T(2, gx + ddx, gy + ddy).objs = []
        T(2, gx + ddx, gy + ddy).turf = HEX
put(2, gx, gy, FOUNTAIN)
put(2, gx - 1, gy, BENCH); put(2, gx + 1, gy, BENCH)
for (ddx, ddy) in [(-1, -1), (1, -1), (-1, 1), (1, 1)]:
    put(2, gx + ddx, gy + ddy, rnd.choice(FLOWERS))
# link maze entrance to terrace path
road(sx, MY + MS + 3, sx, MZ_Y0, COBBLE)
road(sx, MY + MS + 3, PATH_X2, MY + MS + 5, COBBLE)
for x in range(sx, PATH_X1 + 1):
    setfloor(2, x, MY + MS + 4, COBBLE, A_GARDEN)

# --- big pond (north-east) --------------------------------------------------
PC = (80, 107); PRX, PRY = 14, 10
for x in range(1, W + 1):
    for y in range(90, H + 1):
        d = ((x - PC[0]) / PRX) ** 2 + ((y - PC[1]) / PRY) ** 2
        wob = 0.08 * math.sin(x * 0.9) + 0.07 * math.cos(y * 1.3)
        d += wob
        if d <= 0.55:
            setfloor(2, x, y, WATER_POND, A_GARDEN)
        elif d <= 1.0:
            setfloor(2, x, y, WATER_SH, A_GARDEN)
            if rnd.random() < 0.18:
                put(2, x, y, REEDS)
        elif d <= 1.18:
            setfloor(2, x, y, DIRT, A_GARDEN)
            if rnd.random() < 0.20:
                put(2, x, y, REEDS if False else rnd.choice(FLOWERS))
# island with a tree
for (ix, iy) in [(79, 107), (80, 107), (81, 107), (79, 108), (80, 108), (81, 108), (80, 106)]:
    setfloor(2, ix, iy, GRASS, A_GARDEN)
put(2, 80, 107, TREE)
put(2, 79, 106, STATUE_S) if T(2, 79, 106).turf == GRASS else None
# path from terrace to pond + benches
road(66, MY + MS + 3, 70, 98, COBBLE)
road(60, MY + MS + 3, 70, MY + MS + 5, COBBLE)
for (bx, by) in [(68, 100), (68, 112), (93, 107)]:
    if T(2, bx, by).turf not in (WATER_POND, WATER_SH):
        put(2, bx, by, BENCH)
for (rx, ry) in [(66, 96), (95 - 2, 98), (92, 115), (68, 117)]:
    put(2, rx, ry, ROCK)

# lamps along the main path & plaza
for y in range(4, MY - 1, 6):
    for x in (PATH_X1 - 1, PATH_X2 + 1):
        if T(2, x, y).turf in (GRASS, DIRT):
            put(2, x, y, LAMP)
for y in range(MY + MS + 3, MZ_Y0, 4):
    for x in (PATH_X1 - 1, PATH_X2 + 1):
        if T(2, x, y).turf in (GRASS,):
            put(2, x, y, LAMP)

# hedges lining the main path (in front of the parterres)
for y in range(3, MY - 3):
    for x in (PATH_X1 - 2, PATH_X2 + 2):
        t = T(2, x, y)
        if t.turf == GRASS and not t.objs and not (22 <= y <= 30) and y % 3 != 0:
            t.objs.append(HEDGE)

# scatter flora on remaining plain grass
for x in range(2, W):
    for y in range(2, H):
        t = T(2, x, y)
        if t.turf == GRASS and not t.objs:
            r = rnd.random()
            if r < 0.12: t.objs.append(TUFT)
            elif r < 0.17: t.objs.append(rnd.choice(FLOWERS))
            elif r < 0.19: t.objs.append(BUSH)
            elif r < 0.205: t.objs.append(rnd.choice(HERBS))

# --- perimeter fence + gate ---------------------------------------------------
def fence(x, y, pillar=False):
    t = T(2, x, y)
    if pillar:
        t.turf = WALL_EXT; t.objs = []
    else:
        t.turf = GRASS if t.turf != WALL_EXT else GRASS
        t.objs = [BARS]
for x in range(1, W + 1):
    for y in (1, H):
        fence(x, y, pillar=(x % 6 == 1 or x == W))
for y in range(1, H + 1):
    for x in (1, W):
        fence(x, y, pillar=(y % 6 == 1 or y == H))
# gate (bottom edge): pillars at 46 and 51, steel bars between, gargoyles on the inside
for x in range(46, 52):
    T(2, x, 1).turf = GRASS; T(2, x, 1).objs = []
T(2, 46, 1).turf = WALL_EXT; T(2, 51, 1).turf = WALL_EXT
for x in range(47, 51):
    T(2, x, 1).objs = [BARS_GATE]
put(2, 46, 2, GARGOYLE); put(2, 51, 2, GARGOYLE)
road(PATH_X1, 1, PATH_X2, 1, COBBLE); 
for x in range(47, 51):
    T(2, x, 1).objs = [BARS_GATE]
    T(2, x, 1).turf = COBBLE
# spawn (players arrive just inside the gate)
for x in range(47, 51):
    put(2, x, 4, LATEJOIN)
put(2, 48, 5, OBSERVER)

# ============================================================================
# MANOR
# ============================================================================
def fill_footprint(z, ext_wall, int_wall, area=A_HOUSE, x1=0, y1=0, x2=MS - 1, y2=MS - 1):
    for lx in range(x1, x2 + 1):
        for ly in range(y1, y2 + 1):
            ext = lx in (x1, x2) or ly in (y1, y2)
            setfloor(z, *G(lx, ly), ext_wall if ext else int_wall, area)

def windows(z, x1=0, y1=0, x2=MS - 1, y2=MS - 1, floor=BLOCKS, step=4, offset=3):
    for lx in range(x1 + 1, x2):
        for ly in (y1, y2):
            if (lx - x1) % step == offset and T(z, *G(lx, ly)).turf == WALL_EXT and lis_floor(z, lx, ly + (1 if ly == y1 else -1)):
                lfloor(z, lx, ly, floor); lput(z, lx, ly, WINDOW)
    for ly in range(y1 + 1, y2):
        for lx in (x1, x2):
            if (ly - y1) % step == offset and T(z, *G(lx, ly)).turf == WALL_EXT and lis_floor(z, lx + (1 if lx == x1 else -1), ly):
                lfloor(z, lx, ly, floor); lput(z, lx, ly, WINDOW)

def torches(z, x1, y1, x2, y2, spacing=5):
    """Wall sconces along the inside of a room's walls."""
    for lx in range(x1 + 2, x2 - 1, spacing):
        if lis_floor(z, lx, y2) and not T(z, *G(lx, y2)).objs: lput(z, lx, y2, TORCH_N)
    for ly in range(y1 + 2, y2 - 1, spacing):
        if lis_floor(z, x1, ly) and not T(z, *G(x1, ly)).objs: lput(z, x1, ly, TORCH_W)
        if lis_floor(z, x2, ly) and not T(z, *G(x2, ly)).objs: lput(z, x2, ly, TORCH_E)

def pic(z, lx, ly, kind=PAINTING):
    if lis_floor(z, lx, ly) and not T(z, *G(lx, ly)).objs:
        lput(z, lx, ly, kind, pixel_y=32)

def stair_up(z, lx, ly, d=N_, obj=STAIRS):
    """Flight from level z to z+1. S1 on z at (lx,ly); hole on z+1 at (lx,ly); S2 on z+1 one step ahead."""
    dx, dy = {N_: (0, 1), S_: (0, -1), E_: (1, 0), W_: (-1, 0)}[d]
    lput(z, lx, ly, obj, dir=d)
    lfloor(z + 1, lx, ly, OPENSPACE)
    lfloor(z + 1, lx + dx, ly + dy, WOODT)
    lput(z + 1, lx + dx, ly + dy, obj, dir=d)
    links.append((G(lx, ly) + (z,), G(lx + dx, ly + dy) + (z + 1,)))

def dining(z, x1, x2, y, chairs=True):
    for lx in range(x1, x2 + 1):
        lput(z, lx, y, TABLE)
        if chairs and (lx - x1) % 2 == 0:
            if lis_floor(z, lx, y + 1): lput(z, lx, y + 1, CHAIR, dir=S_)
            if lis_floor(z, lx, y - 1): lput(z, lx, y - 1, CHAIR, dir=N_)
    for lx in range(x1, x2 + 1, 3):
        lput(z, lx, y, CANDLE) if False else None

def bookwall(z, x1, x2, y):
    for lx in range(x1, x2 + 1):
        if lis_floor(z, lx, y) and not T(z, *G(lx, y)).objs: lput(z, lx, y, BOOKCASE)

def bedroom(z, x1, y1, x2, y2, bed=BED2, carpet=CARPET_RED, sconces=True):
    lrect(z, x1, y1, x2, y2, WOOD)
    cx = (x1 + x2) // 2
    lrect(z, x1 + 2, y1 + 2, x2 - 2, y2 - 3, carpet) if x2 - x1 >= 6 and y2 - y1 >= 6 else None
    lput(z, cx, y2 - 1, bed)
    lput(z, cx - 2, y2 - 1, DRAWER) if lis_floor(z, cx - 2, y2 - 1) else None
    lput(z, cx + 2, y2 - 1, DRAWER) if lis_floor(z, cx + 2, y2 - 1) else None
    lput(z, x1, y2 - 1, WARDROBE)
    lput(z, x2, y1, CHEST_F)
    lput(z, x1, y1, TABLE) if x2 - x1 > 5 else None
    lput(z, x1, y1 + 1, CHAIR, dir=N_) if x2 - x1 > 5 else None
    if sconces: torches(z, x1, y1, x2, y2, 6)
    pic(z, cx - 3 if cx - 3 > x1 else x1 + 1, y2, PAINTING2)
    pic(z, cx + 3 if cx + 3 < x2 else x2 - 1, y2, PAINTING3)

# ------------------------------------------------------------------ Z1: CELLAR
fill_footprint(1, WALL_STONE, WALL_STONE)
cellar = {
    'servants_hall': (15, 1, 32, 13), 'dungeon': (1, 1, 13, 13), 'armory': (34, 1, 46, 13),
    'great_cellar': (15, 15, 32, 31), 'wine': (1, 15, 13, 31), 'larder': (34, 15, 46, 31),
    'laundry': (1, 33, 13, 46), 'hidden_study': (15, 33, 32, 46), 'crypt': (34, 33, 46, 46),
}
for name, (x1, y1, x2, y2) in cellar.items():
    lrect(1, x1, y1, x2, y2, COBBLE if name not in ('servants_hall', 'hidden_study') else BLOCKS)
# doors / arches
larch(1, 22, 14, 25, 14, BLOCKS)                      # servants hall <-> great cellar
ldoor(1, 14, 7, DOOR_PLAIN, COBBLE); ldoor(1, 33, 7, DOOR_VAULT, COBBLE)
ldoor(1, 14, 23, DOOR_PLAIN, COBBLE); ldoor(1, 33, 23, DOOR_PLAIN, COBBLE)
ldoor(1, 22, 32, DOOR_PLAIN, BLOCKS); ldoor(1, 23, 32, DOOR_PLAIN, BLOCKS)
ldoor(1, 7, 32, DOOR_PLAIN, COBBLE); ldoor(1, 14, 40, DOOR_PLAIN, COBBLE); ldoor(1, 33, 40, DOOR_PLAIN, COBBLE)
# dungeon: three cells
for cy_ in (3, 7, 11):
    for cx_ in range(1, 6):
        pass
for (cx1, cx2) in ((1, 4), (6, 9)):
    pass
lrect(1, 1, 1, 13, 13, COBBLE)
for wy in (5, 9):
    for lx in range(1, 13): lfloor(1, lx, wy, WALL_STONE)
for wy, cy_ in ((5, 3), (9, 7)):
    pass
for (y1_, y2_) in ((1, 4), (6, 8), (10, 13)):
    # each cell is closed on its east side by a bars door; cell interior x1..5
    for lx in range(1, 13):
        pass
for wx in (6,):
    for ly in range(1, 14): lfloor(1, wx, ly, WALL_STONE)
for (cy_) in (3, 7, 11):
    lfloor(1, 6, cy_, COBBLE); lput(1, 6, cy_, DOOR_BARS)
    lput(1, 2, cy_, BEDHAY); lput(1, 4, cy_ + 0, CHEST)
for ly in (5, 9):
    for lx in range(1, 6): lfloor(1, lx, ly, WALL_STONE)
lfloor(1, 7, 6, COBBLE)
# guard room east part of dungeon gets a table
lput(1, 9, 7, TABLE); lput(1, 8, 7, STOOL); lput(1, 10, 7, STOOL)
for (tx, ty) in ((7, 3), (7, 11)): lput(1, tx, ty, TORCH_W)
# servants' hall
dining(1, 18, 29, 7)
lput(1, 23, 13, FIREPLACE); lput(1, 16, 12, RACK); lput(1, 30, 12, RACK)
torches(1, 15, 1, 32, 13, 6)
# armory / vault
for lx in range(35, 46, 2): lput(1, lx, 12, RACK)
for lx in (35, 45): lput(1, lx, 2, CHEST_F)
lput(1, 40, 6, TABLE)
torches(1, 34, 1, 46, 13, 6)
# great cellar: barrels, crates, racks
for lx in range(16, 32, 3):
    lput(1, lx, 30, KEG); lput(1, lx, 16, RACK)
for ly in range(18, 30, 4):
    lput(1, 16, ly, CHEST); lput(1, 31, ly, CHEST)
lput(1, 23, 23, TABLE); lput(1, 24, 23, TABLE)
torches(1, 15, 15, 32, 31, 6)
# wine cellar
for ly in range(16, 31, 2):
    lput(1, 2, ly, KEG); lput(1, 12, ly, RACK)
lput(1, 7, 23, TABLE); lput(1, 6, 23, STOOL); lput(1, 8, 23, STOOL)
torches(1, 1, 15, 13, 31, 6)
# larder with the service stair up
for ly in range(16, 25, 2): lput(1, 46, ly, RACK)
for lx in range(35, 45, 2): lput(1, lx, 16, KEG)
lput(1, 40, 20, TABLE)
stair_up(1, 36, 26, N_)
torches(1, 34, 15, 46, 31, 6)
# laundry + bath
lrect(1, 2, 35, 7, 38, WATER_BATH)
for lx in (10, 12): lput(1, lx, 45, TOILET)
lput(1, 10, 35, RACK); lput(1, 12, 35, RACK)
torches(1, 1, 33, 13, 46, 6)
# hidden study
lrect(1, 18, 36, 29, 43, CARPET_BLK)
bookwall(1, 16, 31, 45)
lput(1, 23, 40, TABLE_F); lput(1, 23, 39, CHAIR, dir=N_); lput(1, 22, 41, GLOBE)
lput(1, 20, 44, CHEST_F)
torches(1, 15, 33, 32, 46, 6)
# crypt
for lx in range(36, 45, 3):
    for ly in (36, 44):
        lput(1, lx, ly, COFFIN)
lput(1, 40, 40, STATUE_K) if False else lput(1, 40, 43, STATUE_S)
torches(1, 34, 33, 46, 46, 6)

# ------------------------------------------------------------------ Z2: GROUND
fill_footprint(2, WALL_EXT, WALL_INT)
rooms2 = {
    'parlor': (1, 1, 13, 13), 'hall': (15, 1, 32, 13), 'dining': (34, 1, 46, 13),
    'library': (1, 15, 13, 31), 'ballroom': (15, 15, 32, 31), 'kitchen': (34, 15, 46, 23),
    'pantry': (34, 25, 46, 31), 'study': (1, 33, 13, 39), 'smoking': (1, 41, 13, 46),
    'conservatory': (15, 33, 32, 46), 'music': (34, 33, 46, 39), 'trophy': (34, 41, 46, 46),
}
floors2 = {'parlor': WOOD, 'hall': MARBLE, 'dining': WOOD, 'library': WOOD, 'ballroom': MARBLE,
           'kitchen': COBBLE, 'pantry': COBBLE, 'study': WOOD, 'smoking': WOOD, 'conservatory': HERRING,
           'music': WOOD, 'trophy': WOOD}
for name, (x1, y1, x2, y2) in rooms2.items():
    lrect(2, x1, y1, x2, y2, floors2[name])
# openings
for lx in (23, 24): ldoor(2, lx, 0, DOOR, BLOCKS)                 # front doors
for lx in (23, 24): ldoor(2, lx, MS - 1, DOOR, BLOCKS)            # back doors
ldoor(2, 47, 19, DOOR_PLAIN, COBBLE); ldoor(2, 0, 23, DOOR, WOODT)
ldoor(2, 14, 7); ldoor(2, 33, 7); ldoor(2, 7, 14); ldoor(2, 40, 14)
larch(2, 21, 14, 26, 14, MARBLE); larch(2, 21, 32, 26, 32, MARBLE)
ldoor(2, 14, 23); ldoor(2, 33, 19, DOOR_PLAIN, COBBLE); ldoor(2, 40, 24, DOOR_PLAIN, COBBLE)
ldoor(2, 7, 32); ldoor(2, 7, 40); ldoor(2, 14, 36); ldoor(2, 14, 43)
ldoor(2, 33, 36); ldoor(2, 33, 43); ldoor(2, 40, 40)
# --- entrance hall: red runner, columns of statues, grand stairs
lrect(2, 21, 1, 26, 13, CARPET_RED)
for lx in (16, 31):
    lput(2, lx, 2, STATUE_K); lput(2, lx, 12, STATUE_K)
lput(2, 19, 2, STATUE_S); lput(2, 28, 2, STATUE_S)
for lx in (17, 18): stair_up(2, lx, 9, N_)
for lx in (29, 30): stair_up(2, lx, 9, N_)
for lx in (20, 27): lput(2, lx, 6, CHAND) if False else None
lput(2, 23, 6, CHAND); lput(2, 24, 6, CHAND) if False else None
pic(2, 22, 13, PAINTING); pic(2, 25, 13, PAINTING3); pic(2, 18, 13, PAINTING2); pic(2, 29, 13, PAINTING2)
torches(2, 15, 1, 32, 13, 5)
# --- parlor
lrect(2, 3, 3, 11, 11, CARPET_PUR)
lput(2, 7, 7, TABLE_F); lput(2, 7, 8, CANDLE) if False else None
for (cx_, cy_, d) in [(5, 7, E_), (9, 7, W_), (7, 5, N_)]:
    lput(2, cx_, cy_, CHAIR, dir=d)
lput(2, 4, 12, COUCH, dir=S_); lput(2, 5, 12, COUCH, dir=S_); lput(2, 9, 12, COUCH, dir=S_); lput(2, 10, 12, COUCH, dir=S_)
lput(2, 7, 13 - 1, FIREPLACE) if False else None
lput(2, 7, 12, FIREPLACE)
lput(2, 2, 2, STATUE_S); lput(2, 12, 2, STATUE_S)
lput(2, 1, 8, MIRROR, pixel_x=-32) if False else None
pic(2, 2, 13 - 0, PAINTING2) if False else None
pic(2, 3, 12 if False else 13 - 1, PAINTING2) if False else None
for lx in (3, 11): pic(2, lx, 13, PAINTING) if False else None
torches(2, 1, 1, 13, 13, 5)
lput(2, 7, 4, CHAND)
# --- dining hall
lrect(2, 36, 3, 44, 11, CARPET_BLK)
dining(2, 37, 43, 7)
lput(2, 36, 7, THRONE); lput(2, 44, 7, THRONE)
lput(2, 40, 7, CANDLE) if False else None
for lx in (36, 44): lput(2, lx, 12, RACK)
lput(2, 40, 12, FIREPLACE)
lput(2, 40, 4, CHAND); lput(2, 40, 10, CHAND)
pic(2, 37, 13, PAINTING); pic(2, 43, 13, PAINTING3)
torches(2, 34, 1, 46, 13, 5)
# --- library
for ly in (16, 18, 20, 22, 24, 26, 28, 30):
    lput(2, 1, ly, BOOKCASE)
bookwall(2, 3, 12, 31); bookwall(2, 2, 12, 15) if False else None
lrect(2, 4, 18, 10, 28, CARPET_RED)
lput(2, 7, 20, TABLE_F); lput(2, 6, 20, CHAIR, dir=E_); lput(2, 8, 20, CHAIR, dir=W_)
lput(2, 7, 26, TABLE_F); lput(2, 6, 26, CHAIR, dir=E_); lput(2, 8, 26, CHAIR, dir=W_)
lput(2, 12, 17, COUCH, dir=W_); lput(2, 12, 18, COUCH, dir=W_)
lput(2, 11, 28, GLOBE)
lput(2, 7, 23, CHAND)
torches(2, 1, 15, 13, 31, 6)
# --- ballroom: marble floor, checker carpet, orchestra dais, chandeliers
lrect(2, 18, 17, 29, 29, CARPET_BLK)
for lx in range(17, 31): lput(2, lx, 31 - 1, CHAIR, dir=S_) if lx % 3 == 0 else None
for ly in (17, 29):
    for lx in (16, 31): lput(2, lx, ly, STATUE_K)
for lx in (19, 28):
    lput(2, lx, 16, TABLE); lput(2, lx + (1 if lx < 24 else -1), 16, TABLE)
for (cx_, cy_) in ((19, 20), (28, 20), (19, 26), (28, 26), (23, 23), (24, 23)):
    lput(2, cx_, cy_, CHAND)
for ly in (19, 23, 27): lput(2, 15, ly, BENCH, dir=E_) if False else None
pic(2, 17, 31, PAINTING); pic(2, 20, 31, PAINTING3); pic(2, 27, 31, PAINTING3); pic(2, 30, 31, PAINTING)
torches(2, 15, 15, 32, 31, 5)
# --- kitchen
for lx in range(35, 46, 2): lput(2, lx, 22, RACK)
lput(2, 36, 16, OVEN); lput(2, 38, 16, OVEN); lput(2, 44, 16, HEARTH)
for lx in range(38, 43): lput(2, lx, 19, TABLE)
for lx in (39, 41): lput(2, lx, 20, STOOL); lput(2, lx, 18, STOOL)
lput(2, 35, 20, KEG); lput(2, 35, 21, KEG)
torches(2, 34, 15, 46, 23, 5)
# --- pantry (service stair down + up)
for lx in range(35, 46, 2): lput(2, lx, 31, RACK)
lput(2, 45, 28, CHEST); lput(2, 45, 29, CHEST)
lput(2, 40, 28, TABLE); lput(2, 41, 28, TABLE)
stair_up(2, 44, 26, N_)
lfloor(2, 36, 26, OPENSPACE)   # opening above the cellar flight (S1 lives on z1, S2 on z2)
lfloor(2, 36, 27, WOODT); lput(2, 36, 27, STAIRS, dir=N_)
torches(2, 34, 25, 46, 31, 5)
# --- study
lrect(2, 3, 35, 11, 38, CARPET_RED)
lput(2, 7, 37, TABLE_F); lput(2, 7, 36, CHAIR, dir=N_) if False else lput(2, 7, 36, CHAIR, dir=N_)
bookwall(2, 1, 12, 39) if False else None
for lx in (2, 4, 10, 12): lput(2, lx, 39, BOOKCASE)
lput(2, 1, 36, GLOBE); lput(2, 12, 34, CHEST_F)
pic(2, 6, 39, PAINTING); pic(2, 8, 39, PAINTING2)
torches(2, 1, 33, 13, 39, 5)
# --- smoking room
lrect(2, 3, 42, 11, 45, CARPET_BLK)
lput(2, 4, 44, COUCH, dir=S_); lput(2, 5, 44, COUCH, dir=S_); lput(2, 9, 44, COUCH, dir=S_); lput(2, 10, 44, COUCH, dir=S_)
lput(2, 7, 43, TABLE); lput(2, 7, 45, FIREPLACE)
lput(2, 1, 43, BEARPELT) if False else None
torches(2, 1, 41, 13, 46, 5)
# --- conservatory (plants)
for lx in range(16, 32):
    for ly in (34, 45):
        if lis_floor(2, lx, ly) and rnd.random() < 0.6: lput(2, lx, ly, rnd.choice(FLOWERS + [BUSH]))
for ly in range(36, 44):
    for lx in (16, 31):
        if lis_floor(2, lx, ly) and rnd.random() < 0.6: lput(2, lx, ly, rnd.choice(FLOWERS + [BUSH]))
lput(2, 23, 39, FOUNTAIN); lput(2, 20, 39, BENCH); lput(2, 27, 39, BENCH)
for (cx_, cy_) in ((19, 36), (28, 36), (19, 43), (28, 43)): lput(2, cx_, cy_, TREE) if False else lput(2, cx_, cy_, BUSH)
torches(2, 15, 33, 32, 46, 6)
# --- music room
lrect(2, 36, 34, 44, 38, CARPET_PUR)
lput(2, 40, 36, TABLE_F); lput(2, 41, 36, TABLE_F)    # (piano stand-in)
lput(2, 40, 35, CHAIR, dir=N_) if False else lput(2, 40, 35, STOOL)
for lx in (36, 44): lput(2, lx, 38, COUCH, dir=S_)
torches(2, 34, 33, 46, 39, 5)
# --- trophy room
lput(2, 40, 46, TROPHY, pixel_y=32) if False else None
for lx in (36, 40, 44): lput(2, lx, 45, STATUE_S)
lrect(2, 36, 42, 44, 44, CARPET_RED)
lput(2, 40, 43, BEARPELT)
for lx in (37, 43): lput(2, lx, 42, CHEST_F)
torches(2, 34, 41, 46, 46, 5)
windows(2)

# ------------------------------------------------------------------ Z3: SECOND FLOOR
fill_footprint(3, WALL_EXT, WALL_INT)
rooms3 = {
    'master': (1, 1, 13, 13), 'gallery': (15, 1, 32, 13), 'guest1': (34, 1, 46, 13),
    'dressing': (1, 15, 13, 22), 'bath': (1, 24, 13, 31), 'lounge': (15, 15, 32, 31),
    'guest2': (34, 15, 46, 22), 'landing': (34, 24, 46, 31), 'guest3': (1, 33, 13, 46),
    'chapel': (15, 33, 32, 46), 'guest4': (34, 33, 46, 39), 'guest5': (34, 41, 46, 46),
}
for name, (x1, y1, x2, y2) in rooms3.items():
    lrect(3, x1, y1, x2, y2, WOOD)
for lx in (23, 24): pass
ldoor(3, 14, 7); ldoor(3, 33, 7); ldoor(3, 7, 14); ldoor(3, 40, 14)
larch(3, 21, 14, 26, 14, WOOD)
ldoor(3, 14, 18); ldoor(3, 14, 27); ldoor(3, 7, 23); ldoor(3, 33, 18); ldoor(3, 33, 27)
ldoor(3, 40, 23); ldoor(3, 14, 36); larch(3, 21, 32, 26, 32, WOOD); ldoor(3, 33, 36); ldoor(3, 33, 43)
ldoor(3, 7, 32); ldoor(3, 40, 40)
# the hall flights come up here (S2 tiles already placed by stair_up); keep carpeted
lrect(3, 21, 1, 26, 13, CARPET_RED)
for lx in (16, 31):
    lput(3, lx, 3, STATUE_K); lput(3, lx, 12, STATUE_K)
for lx in (17, 18, 29, 30):
    pass
lput(3, 23, 6, CHAND); lput(3, 24, 6, CHAND) if False else None
pic(3, 18, 13, PAINTING); pic(3, 22, 13, PAINTING2); pic(3, 25, 13, PAINTING3); pic(3, 29, 13, PAINTING)
lput(3, 20, 12, BENCH); lput(3, 27, 12, BENCH)
torches(3, 15, 1, 32, 13, 5)
# master bedroom (huge)
bedroom(3, 1, 1, 13, 13)
lput(3, 7, 12, FIREPLACE) if lis_floor(3, 7, 12) else None
lput(3, 3, 6, COUCH, dir=E_); lput(3, 3, 7, COUCH, dir=E_); lput(3, 5, 6, TABLE); lput(3, 5, 7, TABLE) if False else None
# guest suites
bedroom(3, 34, 1, 46, 13, BED2, CARPET_BLK)
bedroom(3, 34, 15, 46, 22, BED, CARPET_PUR)
bedroom(3, 1, 33, 13, 46, BED2, CARPET_PUR)
bedroom(3, 34, 33, 46, 39, BED, CARPET_RED)
bedroom(3, 34, 41, 46, 46, BED, CARPET_BLK)
# dressing room: wardrobes + mirrors
for lx in range(1, 13, 2): lput(3, lx, 21, WARDROBE)
lput(3, 6, 16, TABLE_F); lput(3, 6, 17, CHAIR, dir=N_) if False else lput(3, 6, 17, STOOL)
for lx in (3, 9): pic(3, lx, 22, MIRROR) if False else None
lput(3, 12, 16, MIRROR, pixel_y=32) if False else None
pic(3, 4, 21 + 0, MIRROR) if False else None
torches(3, 1, 15, 13, 22, 5)
# bathroom: bath tub + toilet
lrect(3, 2, 26, 8, 29, WATER_BATH)
lput(3, 11, 30, TOILET); lput(3, 12, 30, RACK); lput(3, 3, 25, RACK)
torches(3, 1, 24, 13, 31, 5)
# lounge with stair to 3rd floor
lrect(3, 18, 17, 29, 29, CARPET_PUR)
lput(3, 20, 24, COUCH, dir=N_); lput(3, 21, 24, COUCH, dir=N_); lput(3, 26, 24, COUCH, dir=N_); lput(3, 27, 24, COUCH, dir=N_)
lput(3, 23, 26, TABLE_F); lput(3, 24, 26, TABLE_F)
for ly in (28,):
    for lx in (16, 31): lput(3, lx, ly, STATUE_S)
for ly in (16, 18, 20): lput(3, 16, ly, BOOKCASE); lput(3, 31, ly, BOOKCASE)
lput(3, 23, 28, CHAND); lput(3, 24, 28, CHAND) if False else None
stair_up(3, 23, 20, N_) ; stair_up(3, 24, 20, N_)
pic(3, 17, 31, PAINTING); pic(3, 20, 31, PAINTING3); pic(3, 27, 31, PAINTING2); pic(3, 30, 31, PAINTING)
torches(3, 15, 15, 32, 31, 5)
# servants' landing (hole of the service flight lives here)
lrect(3, 36, 26, 45, 30, WOODT)
lput(3, 40, 30, RACK) ; lput(3, 42, 30, RACK); lput(3, 36, 30, CHEST)
torches(3, 34, 24, 46, 31, 5)
# chapel
lrect(3, 20, 36, 27, 44, CARPET_RED)
for ly in range(37, 44, 2):
    lput(3, 19, ly, BENCH, dir=E_); lput(3, 28, ly, BENCH, dir=W_)
lput(3, 23, 45, TABLE_F); lput(3, 24, 45, TABLE_F); lput(3, 23, 34, CHAND) if False else lput(3, 23, 40, CHAND)
for lx in (16, 31): lput(3, lx, 45, STATUE_S)
torches(3, 15, 33, 32, 46, 5)
windows(3)

# ------------------------------------------------------------------ Z4: THIRD FLOOR (inset)
I0, I1 = 6, 41
# roof ring on the part of z4 above the z3 rooms that is not inside the inset
for lx in range(0, MS):
    for ly in range(0, MS):
        if not (I0 <= lx <= I1 and I0 <= ly <= I1):
            lfloor(4, lx, ly, ROOFTOP, A_ROOF)
fill_footprint(4, WALL_EXT, WALL_INT, A_HOUSE, I0, I0, I1, I1)
rooms4 = {
    'attic_sw': (7, 7, 16, 16), 'attic_s': (18, 7, 29, 16), 'attic_se': (31, 7, 40, 16),
    'sewing': (7, 18, 16, 29), 'observatory': (18, 18, 29, 29), 'treasury': (31, 18, 40, 29),
    'attic_nw': (7, 31, 16, 40), 'attic_n': (18, 31, 29, 40), 'attic_ne': (31, 31, 40, 40),
}
for name, (x1, y1, x2, y2) in rooms4.items():
    lrect(4, x1, y1, x2, y2, WOOD)
ldoor(4, 17, 11); ldoor(4, 30, 11); ldoor(4, 17, 23); ldoor(4, 30, 23); ldoor(4, 17, 35); ldoor(4, 30, 35)
ldoor(4, 12, 17); ldoor(4, 35, 17); ldoor(4, 12, 30); ldoor(4, 35, 30)
ldoor(4, 23, 17); ldoor(4, 23, 30)
# servants' attic bedrooms: bunks
for (x1, y1, x2, y2) in [rooms4['attic_sw'], rooms4['attic_se'], rooms4['attic_nw'], rooms4['attic_ne']]:
    for lx in range(x1 + 1, x2, 3):
        lput(4, lx, y1 + 1, BEDHAY); lput(4, lx, y2 - 1, BEDHAY)
    lput(4, x1, (y1 + y2) // 2, CHEST); lput(4, x2, (y1 + y2) // 2, WARDROBE)
    torches(4, x1, y1, x2, y2, 5)
# south hall: music loft
(x1, y1, x2, y2) = rooms4['attic_s']
lrect(4, x1 + 1, y1 + 1, x2 - 1, y2 - 1, CARPET_PUR)
lput(4, 23, 10, TABLE_F); lput(4, 24, 10, TABLE_F); lput(4, 22, 12, COUCH, dir=S_); lput(4, 25, 12, COUCH, dir=S_)
torches(4, x1, y1, x2, y2, 5)
# north hall: storage
(x1, y1, x2, y2) = rooms4['attic_n']
for lx in range(x1 + 1, x2, 2): lput(4, lx, y2 - 1, WARDROBE); lput(4, lx, y1 + 1, CHEST)
torches(4, x1, y1, x2, y2, 5)
# sewing room
(x1, y1, x2, y2) = rooms4['sewing']
for ly in range(y1 + 1, y2, 2): lput(4, x1, ly, DRAWER)
lput(4, 11, 22, TABLE); lput(4, 12, 22, TABLE); lput(4, 11, 23, STOOL)
torches(4, x1, y1, x2, y2, 5)
# treasury
(x1, y1, x2, y2) = rooms4['treasury']
lrect(4, x1 + 1, y1 + 1, x2 - 1, y2 - 1, CARPET_BLK)
for ly in range(y1 + 1, y2, 3): lput(4, x2, ly, CHEST_F); lput(4, x1, ly, CHEST_F)
lput(4, 35, 24, TABLE_F); lput(4, 36, 24, TABLE_F)
torches(4, x1, y1, x2, y2, 5)
# observatory: telescope, globe, desk, hole for the stairs
(x1, y1, x2, y2) = rooms4['observatory']
lrect(4, x1 + 1, y1 + 1, x2 - 1, y2 - 1, CARPET_RED)
lput(4, 20, 27, TELESCOPE); lput(4, 27, 27, GLOBE)
lput(4, 23, 27, TABLE_F); lput(4, 24, 27, TABLE_F); lput(4, 23, 26, CHAIR, dir=S_) if False else None
for ly in range(19, 28, 3): lput(4, 18, ly, BOOKCASE); lput(4, 29, ly, BOOKCASE)
lput(4, 25, 24, CHAND) if False else None
torches(4, x1, y1, x2, y2, 5)
# balustrade on the roof edge
windows(4, I0, I0, I1, I1)

# ============================================================================
# External touches: porch pillars + steps flowers, window boxes
# ============================================================================
for lx in (21, 26):
    for ly in (-1, -2):
        pass
for (px, py) in [(MX + 21, MY - 1), (MX + 26, MY - 1)]:
    put(2, px, py, STATUE_S)
for lx in range(2, MS - 2, 3):
    gx_, gy_ = G(lx, -1)
    if T(2, gx_, gy_).turf == GRASS and not T(2, gx_, gy_).objs and not (PATH_X1 - 3 <= gx_ <= PATH_X2 + 3):
        T(2, gx_, gy_).objs.append(rnd.choice(FLOWERS))

# ============================================================================
# Lobby landmark (hidden inside the cellar) so new_player mobs have a home
# ============================================================================
put(1, *G(23, 20), NEWPLAYER)
# bandit NPC (test enemy) in the front garden, east of the fountain plaza
put(2, 58, 24, '/mob/living/carbon/human/species/human/northern/campaign_bandit')
# small fire for the branding scene: a dense, lit brazier that cannot be climbed on
put(2, 62, 22, '/obj/machinery/light/rogue/firebowl{climbable = 0}')
# ============================================================================
# Validation: allowed types
# ============================================================================
def collect_known():
    known = set()
    for f in glob.glob(REPO + '/_maps/map_files/**/*.dmm', recursive=True):
        s = open(f, errors='replace').read()
        known.update(re.findall(r'(/(?:turf|obj|area|mob)/[A-Za-z0-9_/]+)', s))
    for f in glob.glob(REPO + '/code/**/*.dm', recursive=True) + glob.glob(REPO + '/modular*/**/*.dm', recursive=True):
        for line in open(f, errors='replace'):
            m = re.match(r'^(/(?:turf|obj|area|mob)/[A-Za-z0-9_/]+)\s*$', line.rstrip('\n'))
            if m: known.add(m.group(1))
            m = re.match(r'^(/(?:turf|obj|area|mob)/[A-Za-z0-9_/]+)\s*[({/]', line)
            if m: known.add(m.group(1))
    return known
known = collect_known()
used = set()
for lvl in grid:
    for t in lvl.values():
        used.add(t.turf); used.add(t.area)
        for o in t.objs: used.add(o.split('{')[0])
missing = sorted(u for u in used if u not in known)
print('used types:', len(used), 'missing:', missing)

# ============================================================================
# Connectivity check (BFS across z through stair links)
# ============================================================================
def passable(z, x, y):
    t = T(z, x, y)
    if t.turf in BLOCKING_TURF: return False
    if t.turf == WATER_POND: return False
    for o in t.objs:
        base = o.split('{')[0]
        if base.startswith(DENSE_PREFIXES) and base not in ('/obj/structure/bed/rogue/inn/wool', '/obj/structure/bed/rogue/inn/wooldouble', '/obj/structure/bed/rogue/inn/hay') and not base.startswith('/obj/structure/chair'):
            return False
    return True
doors_ok = set()
start = (48, 3, 2)
seen = {start}; q = deque([start])
adj_links = {}
for a, b in links:
    adj_links.setdefault(a, []).append(b); adj_links.setdefault(b, []).append(a)
while q:
    x, y, z = q.popleft()
    nbrs = [(x + 1, y, z), (x - 1, y, z), (x, y + 1, z), (x, y - 1, z)] + adj_links.get((x, y, z), [])
    for n in nbrs:
        if n in seen: continue
        nx, ny, nz = n
        if not (1 <= nx <= W and 1 <= ny <= H): continue
        # stair partner tiles are always passable
        if passable(nz, nx, ny) or n in adj_links:
            seen.add(n); q.append(n)
# every room interior floor tile should be reachable
unreach = {}
for lvl_name, rooms, z in (('cellar', cellar, 1), ('ground', rooms2, 2), ('second', rooms3, 3), ('third', rooms4, 4)):
    for name, (x1, y1, x2, y2) in rooms.items():
        tot = reach = 0
        for lx in range(x1, x2 + 1):
            for ly in range(y1, y2 + 1):
                if passable(z, *G(lx, ly)):
                    tot += 1
                    if G(lx, ly) + (z,) in seen: reach += 1
        if tot and reach < tot:
            unreach[f'{lvl_name}:{name}'] = f'{reach}/{tot}'
print('rooms with unreachable floor:', unreach)
# maze solvable: goal reachable?
print('maze goal reachable:', (gx - 1, gy - 1, 2) in seen, ' pond-side bench tile reachable:', (68, 100, 2) in seen)

# ============================================================================
# Write DMM in TGM format (the game's map loader detects `"key" = (` + newline as TGM:
# one grid set per column x and z, lines from y=H down to y=1)
# ============================================================================
alphabet = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ'
keys = {}
defs = []
def keyfor(t):
    sig = (tuple(t.objs), t.turf, t.area)
    if sig not in keys:
        n = len(keys)
        keys[sig] = alphabet[n // 52] + alphabet[n % 52]
        defs.append((keys[sig], sig))
    return keys[sig]
def tgm_member(entry):
    """'/obj/x{dir = 1; pixel_y = 32}' -> TGM lines."""
    if '{' not in entry:
        return [entry + ',']
    path, rest = entry.split('{', 1)
    edits = [e.strip() for e in rest.rstrip('}').split(';') if e.strip()]
    lines = [path + '{']
    for i, e in enumerate(edits):
        lines.append('\t' + e + (';' if i < len(edits) - 1 else ''))
    lines.append('\t},')
    return lines
cols = {}
for z in range(1, Z + 1):
    for x in range(1, W + 1):
        cols[(x, z)] = [keyfor(T(z, x, y)) for y in range(H, 0, -1)]
assert len(keys) <= 52 * 52, len(keys)
out = ['//MAP CONVERTED BY dmm2tgm.py THIS HEADER COMMENT PREVENTS RECONVERSION, DO NOT REMOVE']
for k, (objs, turf, area) in defs:
    lines = []
    for o in objs:
        lines += tgm_member(o)
    lines.append(turf + ',')
    lines.append(area + ')')
    out.append('"%s" = (\n%s' % (k, '\n'.join(lines)))
for z in range(1, Z + 1):
    for x in range(1, W + 1):
        out.append('(%d,1,%d) = {"\n%s\n"}' % (x, z, '\n'.join(cols[(x, z)])))
os.makedirs(REPO + '/_maps/map_files/manor', exist_ok=True)
open(REPO + '/_maps/map_files/manor/manor.dmm', 'w').write('\n'.join(out) + '\n')
print('tile definitions:', len(keys))

# ---- optional preview render -------------------------------------------------
if '--render' in sys.argv:
    from PIL import Image
    colors = {GRASS: (70,130,60), DIRT: (130,100,60), ROAD: (150,120,80), COBBLE: (150,150,150), BLOCKS: (175,175,170),
              HEX: (190,190,185), HERRING: (165,140,110), TILE: (200,200,200), MARBLE: (230,230,235), WOOD: (150,100,55),
              WOODT: (140,90,50), CARPET_RED: (160,30,40), CARPET_BLK: (40,40,70), CARPET_PUR: (110,50,130),
              ROOFTOP: (90,60,60), NATSTONE: (110,110,110), WATER_SH: (90,160,210), WATER_POND: (30,90,170),
              WATER_BATH: (110,190,230), OPENSPACE: (15,15,25), BEDROCK: (35,30,30), WALL_EXT: (90,90,95),
              WALL_INT: (110,80,50), WALL_STONE: (70,70,75)}
    sc = 6
    for z in range(1, Z + 1):
        im = Image.new('RGB', (W * sc, H * sc))
        px = im.load()
        for (x, y), t in grid[z - 1].items():
            c = colors.get(t.turf, (255, 0, 255))
            for o in t.objs:
                b = o.split('{')[0]
                if b.startswith('/obj/structure/stairs'): c = (255, 255, 0)
                elif b.startswith('/obj/structure/mineral_door') : c = (210, 140, 40)
                elif b.startswith('/obj/structure/roguewindow'): c = (120, 220, 255)
                elif b.startswith('/obj/structure/bars'): c = (200, 200, 200)
                elif b.startswith('/obj/structure/flora/roguegrass/bush/wall'): c = (20, 90, 30)
                elif b.startswith('/obj/structure/flora/roguetree'): c = (10, 70, 20)
                elif b.startswith('/obj/structure/flora/ausbushes'): c = (230, 120, 200)
                elif b.startswith(DENSE_PREFIXES): c = (60, 40, 20)
                elif b.startswith('/obj/effect/landmark'): c = (255, 255, 255)
            for dx in range(sc):
                for dy in range(sc):
                    px[(x - 1) * sc + dx, (H - y) * sc + dy] = c
        im.save(f'/home/claude/preview_z{z}.png')
    print('rendered')
