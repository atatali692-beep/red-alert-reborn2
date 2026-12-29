#!/usr/bin/env python3
"""
RED ALERT REBORN — Stage 2 Offline Map Simulator & Composite Preview Generator.

Mirrors WorldManager.load_map_data() strictly in Python stdlib (zero pip deps) to:
  1. Validate all 3 JSON maps (terrain counts, auto-tile bitmasks, BFS dry pathfinding,
     building placement footprint clearances, chunk partition counts, iso bounds scaling).
  2. Render docs/preview_stage2_battlefield.png (Frontier Crossing isometric slice using
     the real 512x512 terrain_atlas.png + painted buildings, units, and explosion).
  3. Render docs/preview_stage2_maps.png (side-by-side tactical minimap strip of all 3 maps).

IMPORTANT: These are OFFLINE PIPELINE COMPOSITE PREVIEWS, NOT live Godot runtime screenshots.
"""

from __future__ import annotations

import collections
import json
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REPO_ROOT = ROOT.parent
MAPS_DIR = ROOT / "data" / "maps"
SPRITES_DIR = ROOT / "assets" / "sprites"
DOCS_DIR = REPO_ROOT / "docs"

sys.path.insert(0, str(ROOT / "tools"))
from bake_isometric_assets import ImageRGBA, clamp_u8, load_image_rgba  # noqa: E402

DIR_NE, DIR_SE, DIR_SW, DIR_NW = 1, 2, 4, 8
T_GRASS, T_ROAD, T_WATER, T_CLIFF, T_BRIDGE, T_ORE, T_DIRT, T_RAMP = range(8)
NAME_MAP = {
    "grass": T_GRASS, "road": T_ROAD, "water": T_WATER, "cliff": T_CLIFF,
    "bridge": T_BRIDGE, "ore": T_ORE, "dirt": T_DIRT, "ramp": T_RAMP,
}


class SimWorld:
    def __init__(self, data: dict) -> None:
        self.data = data
        self.map_id = data["map_id"]
        self.title = data["title"]
        self.w = int(data["width"])
        self.h = int(data["height"])
        n = self.w * self.h
        self.terrain = [T_GRASS] * n
        self.elev = [0] * n
        self.ore = [0] * n
        self.shore = [0] * n
        self.road = [0] * n
        self.cliff_edge = [0] * n
        self.vseed = [abs((x * 73 + y * 137 + x * y * 13) % 251) for y in range(self.h) for x in range(self.w)]
        self.build_data()

    def in_bounds(self, x: int, y: int) -> bool:
        return 0 <= x < self.w and 0 <= y < self.h

    def get_t(self, x: int, y: int) -> int:
        return self.terrain[y * self.w + x] if self.in_bounds(x, y) else T_CLIFF

    def get_z(self, x: int, y: int) -> int:
        return self.elev[y * self.w + x] if self.in_bounds(x, y) else 0

    def paint(self, x: int, y: int, tv: int, zv: int, only_on: list[str]) -> None:
        if not self.in_bounds(x, y):
            return
        if only_on and self.get_t(x, y) not in [NAME_MAP[s] for s in only_on]:
            return
        idx = y * self.w + x
        self.terrain[idx] = tv
        if zv >= 0:
            self.elev[idx] = zv

    def paint_road(self, x: int, y: int, tv: int, zv: int, keep_bridge: bool) -> None:
        if not self.in_bounds(x, y):
            return
        cur = self.get_t(x, y)
        if cur in (T_WATER, T_CLIFF, T_RAMP) or (keep_bridge and cur == T_BRIDGE):
            return
        self.terrain[y * self.w + x] = tv
        if zv >= 0:
            self.elev[y * self.w + x] = zv

    def build_data(self) -> None:
        for f in self.data.get("features", []):
            op = f.get("op", "")
            tv = NAME_MAP.get(f.get("terrain", "grass"), T_GRASS)
            zv = int(f.get("elevation", -1))
            only_on = f.get("only_on", [])
            if op == "rect":
                for y in range(int(f["y"]), int(f["y"]) + int(f["h"])):
                    for x in range(int(f["x"]), int(f["x"]) + int(f["w"])):
                        self.paint(x, y, tv, zv, only_on)
            elif op == "diag_band":
                axis = f.get("axis", "x+y")
                dmin, dmax = int(f["min"]), int(f["max"])
                for y in range(self.h):
                    for x in range(self.w):
                        v = (x - y) if axis == "x-y" else (x + y)
                        if dmin <= v <= dmax:
                            self.paint(x, y, tv, zv, only_on)
            elif op == "ellipse":
                cx, cy, rx, ry = float(f["cx"]), float(f["cy"]), float(f["rx"]), float(f["ry"])
                for y in range(self.h):
                    for x in range(self.w):
                        if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                            self.paint(x, y, tv, zv, only_on)
            elif op == "line":
                pts = f["points"]
                kb = bool(f.get("keep_bridge", True))
                for i in range(len(pts) - 1):
                    x, y = int(pts[i][0]), int(pts[i][1])
                    tx, ty = int(pts[i + 1][0]), int(pts[i + 1][1])
                    while x != tx:
                        self.paint_road(x, y, tv, zv, kb)
                        x += 1 if tx > x else -1
                    while y != ty:
                        self.paint_road(x, y, tv, zv, kb)
                        y += 1 if ty > y else -1
                    self.paint_road(tx, ty, tv, zv, kb)
            elif op == "ore_field":
                ocx, ocy, rad, rich = int(f["cx"]), int(f["cy"]), int(f["radius"]), int(f["richness"])
                for oy in range(-rad, rad + 1):
                    for ox in range(-rad, rad + 1):
                        d = abs(ox) + abs(oy)
                        if d <= rad + 1 and self.in_bounds(ocx + ox, ocy + oy):
                            if self.get_t(ocx + ox, ocy + oy) in (T_GRASS, T_DIRT):
                                idx = (ocy + oy) * self.w + (ocx + ox)
                                self.terrain[idx] = T_ORE
                                self.ore[idx] = int(round(rich * max(0.25, 1.0 - d / (rad + 2))))
            elif op == "dirt_scatter":
                seed = int(f.get("seed", 17))
                cnt = int(f.get("count", 24))
                r = int(f.get("radius", 1))
                for i in range(cnt):
                    seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF
                    sx = 1 + (seed % (self.w - 2))
                    seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF
                    sy = 1 + (seed % (self.h - 2))
                    for dy in range(-r, r + 1):
                        for dx in range(-r, r + 1):
                            if abs(dx) + abs(dy) <= r and self.get_t(sx + dx, sy + dy) == T_GRASS:
                                self.terrain[(sy + dy) * self.w + (sx + dx)] = T_DIRT
            elif op == "cells":
                for item in f.get("items", []):
                    self.paint(int(item[0]), int(item[1]), NAME_MAP[item[2]], int(item[3]), [])

        for y in range(self.h):
            for x in range(self.w):
                idx = y * self.w + x
                t, z = self.terrain[idx], self.elev[idx]
                if t == T_WATER:
                    sm = 0
                    if self.in_bounds(x, y - 1) and self.get_t(x, y - 1) != T_WATER: sm |= DIR_NE
                    if self.in_bounds(x + 1, y) and self.get_t(x + 1, y) != T_WATER: sm |= DIR_SE
                    if self.in_bounds(x, y + 1) and self.get_t(x, y + 1) != T_WATER: sm |= DIR_SW
                    if self.in_bounds(x - 1, y) and self.get_t(x - 1, y) != T_WATER: sm |= DIR_NW
                    self.shore[idx] = sm
                if t in (T_ROAD, T_BRIDGE):
                    rm = 0
                    if self.in_bounds(x, y - 1) and self.get_t(x, y - 1) in (T_ROAD, T_BRIDGE, T_RAMP): rm |= DIR_NE
                    if self.in_bounds(x + 1, y) and self.get_t(x + 1, y) in (T_ROAD, T_BRIDGE, T_RAMP): rm |= DIR_SE
                    if self.in_bounds(x, y + 1) and self.get_t(x, y + 1) in (T_ROAD, T_BRIDGE, T_RAMP): rm |= DIR_SW
                    if self.in_bounds(x - 1, y) and self.get_t(x - 1, y) in (T_ROAD, T_BRIDGE, T_RAMP): rm |= DIR_NW
                    self.road[idx] = rm
                if z > 0:
                    cm = 0
                    if self.get_z(x + 1, y) < z: cm |= DIR_SE
                    if self.get_z(x, y + 1) < z: cm |= DIR_SW
                    self.cliff_edge[idx] = cm

    def is_walkable(self, x: int, y: int) -> bool:
        return self.in_bounds(x, y) and self.get_t(x, y) not in (T_WATER, T_CLIFF)

    def bfs_path_len(self, start: tuple[int, int], goal: tuple[int, int]) -> int:
        q = collections.deque([(start, 0)])
        seen = {start}
        while q:
            (x, y), d = q.popleft()
            if (x, y) == goal:
                return d
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if (nx, ny) not in seen and self.is_walkable(nx, ny):
                    seen.add((nx, ny))
                    q.append(((nx, ny), d + 1))
        return -1

    def stats(self) -> dict:
        counts = collections.Counter(self.terrain)
        pu = self.data["player_units"][0]["cell"]
        eu = self.data["enemy_units"][0]["cell"]
        p_start = (int(pu[0]), int(pu[1]))
        e_goal = (int(eu[0]), int(eu[1]))
        plen = self.bfs_path_len(p_start, e_goal)
        collisions = 0
        for grp in ("player_buildings", "enemy_buildings"):
            for b in self.data.get(grp, []):
                bx, by = b["cell"]
                for yy in range(by, by + 3):
                    for xx in range(bx, bx + 3):
                        if self.get_t(xx, yy) in (T_WATER, T_CLIFF):
                            collisions += 1
        for grp in ("player_units", "enemy_units"):
            for u in self.data.get(grp, []):
                ux, uy = u["cell"]
                if self.get_t(ux, uy) in (T_WATER, T_CLIFF):
                    collisions += 1
        cx = math.ceil(self.w / 8)
        cy = math.ceil(self.h / 8)
        return {
            "map_id": self.map_id,
            "size": f"{self.w}x{self.h}",
            "chunks": cx * cy,
            "water": counts[T_WATER],
            "shore_edges": sum(1 for m in self.shore if m > 0),
            "bridges": counts[T_BRIDGE],
            "roads": counts[T_ROAD],
            "cliffs": counts[T_CLIFF],
            "ramps": counts[T_RAMP],
            "dirt": counts[T_DIRT],
            "ore": counts[T_ORE],
            "dry_path_steps": plen,
            "spawn_collisions": collisions,
        }


def draw_rect_solid(img: ImageRGBA, x0: int, y0: int, w: int, h: int, col: tuple[int, int, int, int]) -> None:
    r, g, b, a = col
    for y in range(max(0, y0), min(img.h, y0 + h)):
        for x in range(max(0, x0), min(img.w, x0 + w)):
            img.set(x, y, r, g, b, a)


def render_minimap_strip(worlds: list[SimWorld]) -> None:
    panel = 288
    gap = 24
    pad = 24
    W = pad * 2 + panel * len(worlds) + gap * (len(worlds) - 1)
    H = panel + pad * 2 + 24
    canvas = ImageRGBA(W, H)
    draw_rect_solid(canvas, 0, 0, W, H, (20, 24, 28, 255))

    color_map = {
        T_GRASS: (74, 108, 56, 255),
        T_DIRT: (128, 104, 68, 255),
        T_ROAD: (116, 118, 120, 255),
        T_BRIDGE: (176, 170, 152, 255),
        T_WATER: (26, 98, 150, 255),
        T_CLIFF: (106, 94, 82, 255),
        T_RAMP: (182, 156, 114, 255),
        T_ORE: (234, 182, 46, 255),
    }

    for i, sw in enumerate(worlds):
        ox = pad + i * (panel + gap)
        oy = pad
        draw_rect_solid(canvas, ox - 2, oy - 2, panel + 4, panel + 4, (90, 108, 124, 255))
        cell = panel / sw.w
        for y in range(sw.h):
            for x in range(sw.w):
                idx = y * sw.w + x
                r, g, b, a = color_map[sw.terrain[idx]]
                z = sw.elev[idx]
                if z > 0 and sw.terrain[idx] != T_CLIFF:
                    r, g, b = clamp_u8(r * (1.0 + 0.14 * z)), clamp_u8(g * (1.0 + 0.14 * z)), clamp_u8(b * (1.0 + 0.14 * z))
                if sw.terrain[idx] == T_WATER and sw.shore[idx] > 0:
                    r, g, b = clamp_u8(r + 24), clamp_u8(g + 34), clamp_u8(b + 30)
                draw_rect_solid(
                    canvas,
                    int(ox + x * cell),
                    int(oy + y * cell),
                    int(math.ceil(cell)),
                    int(math.ceil(cell)),
                    (r, g, b, a),
                )
        for pb in sw.data.get("player_buildings", []):
            bx, by = pb["cell"]
            draw_rect_solid(canvas, int(ox + bx * cell) - 4, int(oy + by * cell) - 4, 10, 10, (70, 168, 255, 255))
        for eb in sw.data.get("enemy_buildings", []):
            bx, by = eb["cell"]
            draw_rect_solid(canvas, int(ox + bx * cell) - 4, int(oy + by * cell) - 4, 10, 10, (240, 74, 68, 255))
        for pu in sw.data.get("player_units", []):
            ux, uy = pu["cell"]
            draw_rect_solid(canvas, int(ox + ux * cell) - 2, int(oy + uy * cell) - 2, 5, 5, (148, 224, 255, 255))
        for eu in sw.data.get("enemy_units", []):
            ux, uy = eu["cell"]
            draw_rect_solid(canvas, int(ox + ux * cell) - 2, int(oy + uy * cell) - 2, 5, 5, (255, 130, 118, 255))

    canvas.save_png(DOCS_DIR / "preview_stage2_maps.png")


def render_stage2_isometric_preview(sw: SimWorld, meta: dict) -> None:
    terrain = load_image_rgba(SPRITES_DIR / "terrain_atlas.png")
    ore = load_image_rgba(SPRITES_DIR / "ore_atlas.png")
    buildings = load_image_rgba(SPRITES_DIR / "buildings_atlas.png")
    exp = load_image_rgba(SPRITES_DIR / "explosion_atlas.png")
    van = load_image_rgba(SPRITES_DIR / "vanguard_tank_atlas.png")
    iron = load_image_rgba(SPRITES_DIR / "ironclad_tank_atlas.png")
    harv = load_image_rgba(SPRITES_DIR / "harvester_atlas.png")
    inf = load_image_rgba(SPRITES_DIR / "infantry_atlas.png")

    W, H = 1280, 720
    canvas = ImageRGBA(W, H)
    draw_rect_solid(canvas, 0, 0, W, H, (28, 34, 26, 255))

    tmeta = meta["terrain"]["tiles"]
    tile_cache = {k: terrain.crop(*v) for k, v in tmeta.items()}

    def g2s(wx: float, wy: float, wz: float = 0.0) -> tuple[int, int]:
        # Centered directly on the river + both bridges + bases + ramp plateau
        cx, cy = 14.5, 16.5
        sx = (wx - wy - (cx - cy)) * 64.0 + W * 0.5
        sy = (wx + wy - (cx + cy)) * 32.0 - wz * 20.0 + H * 0.5
        return int(sx), int(sy)

    for y in range(sw.h):
        for x in range(sw.w):
            sx, sy = g2s(x, y, sw.get_z(x, y))
            if sx < -140 or sx > W + 140 or sy < -100 or sy > H + 120:
                continue
            idx = y * sw.w + x
            t, z, v = sw.terrain[idx], sw.elev[idx], sw.vseed[idx]
            if z > 0:
                cm = sw.cliff_edge[idx]
                drop = z * 20
                if cm & DIR_SW:
                    canvas.blit_alpha(tile_cache["cliff_wall_l"].resize_bilinear(64, 32 + drop), sx - 64, sy)
                if cm & DIR_SE:
                    canvas.blit_alpha(tile_cache["cliff_wall_r"].resize_bilinear(64, 32 + drop), sx, sy)
            if t == T_GRASS:
                key = "grass_wild" if v % 5 == 0 else ("grass_b" if v % 5 <= 2 else "grass_a")
            elif t == T_DIRT:
                key = ("dirt_edge", "dirt_patch_a", "dirt_patch_b")[v % 3]
            elif t == T_ROAD:
                rm = sw.road[idx]
                ne, se, sw_b, nw = bool(rm & DIR_NE), bool(rm & DIR_SE), bool(rm & DIR_SW), bool(rm & DIR_NW)
                cnt = ne + se + sw_b + nw
                if cnt >= 3: key = "road_cross"
                elif ne and se: key = "road_curve_ne_se"
                elif se and sw_b: key = "road_curve_se_sw"
                elif sw_b and nw: key = "road_curve_sw_nw"
                elif nw and ne: key = "road_curve_nw_ne"
                elif ne or sw_b: key = "road_nw_se"
                else: key = "road_ne_sw"
            elif t == T_WATER:
                key = "water_a" if (x + y) % 2 == 0 else "water_b"
            elif t == T_BRIDGE:
                rm = sw.road[idx]
                ns = bool(rm & (DIR_NE | DIR_SW))
                ew = bool(rm & (DIR_NW | DIR_SE))
                key = "bridge_ne_sw" if (ns and not ew) else "bridge_nw_se"
            elif t == T_CLIFF:
                key = "cliff_rock"
            elif t == T_RAMP:
                ns = sw.get_z(x, y - 1) != z or sw.get_z(x, y + 1) != z
                key = "ramp_ne_sw" if ns else "ramp_nw_se"
            else:
                key = "ore_ground"

            canvas.blit_alpha(tile_cache[key], sx - 64, sy - 32)
            if t == T_WATER:
                sm = sw.shore[idx]
                if sm & DIR_NE: canvas.blit_alpha(tile_cache["shore_ne"], sx - 64, sy - 32)
                if sm & DIR_SE: canvas.blit_alpha(tile_cache["shore_se"], sx - 64, sy - 32)
                if sm & DIR_SW: canvas.blit_alpha(tile_cache["shore_sw"], sx - 64, sy - 32)
                if sm & DIR_NW: canvas.blit_alpha(tile_cache["shore_nw"], sx - 64, sy - 32)
            elif t == T_ORE:
                st = min(3, max(0, sw.ore[idx] // 260))
                canvas.blit_alpha(ore.crop(st * 128, 0, 128, 128).resize_bilinear(92, 92), sx - 46, sy - 68)

    items = []
    bmap = meta["buildings"]["buildings"]
    for b in sw.data["player_buildings"] + sw.data["enemy_buildings"]:
        bx, by = b["cell"]
        btype = b["type"]
        style = {
            "aegis_command_hub": "hq_aegis", "aegis_power_core": "power_aegis",
            "aegis_barracks": "barracks_aegis", "iron_outpost_hq": "hq_pact",
            "iron_depot": "barracks_pact",
        }[btype]
        entry = bmap[style]
        items.append((bx + by + 1.0, "b", bx + 1.0, by + 1.0, entry))
    for u in sw.data["player_units"] + sw.data["enemy_units"]:
        ux, uy = u["cell"]
        items.append((ux + uy, "u", ux, uy, u["type"]))
    items.sort(key=lambda it: it[0])

    for _, kind, wx, wy, payload in items:
        sx, sy = g2s(wx, wy, sw.get_z(int(wx), int(wy)))
        if kind == "b":
            rx, ry, rw, rh = payload["rect"]
            ax, ay = payload["anchor"]
            sp = buildings.crop(rx, ry, rw, rh).resize_bilinear(int(rw * 0.72), int(rh * 0.72))
            canvas.blit_alpha(sp, int(sx - sp.w * ax), int(sy - sp.h * ay))
        else:
            if payload == "aegis_vanguard":
                sp = van.crop(7 * 256 - 4 * 256, 256, 256, 256).resize_bilinear(126, 126)
                canvas.blit_alpha(sp, sx - 63, sy - 70)
            elif payload == "iron_brawler":
                sp = iron.crop(3 * 256, 0, 256, 256).resize_bilinear(136, 136)
                canvas.blit_alpha(sp, sx - 68, sy - 76)
            elif payload == "aegis_harvester":
                sp = harv.crop(3 * 256, 256, 256, 256).resize_bilinear(142, 142)
                canvas.blit_alpha(sp, sx - 71, sy - 80)
            elif payload == "aegis_striker":
                sp = inf.crop(7 * 128, 128, 128, 128).resize_bilinear(54, 54)
                canvas.blit_alpha(sp, sx - 27, sy - 48)
            else:
                sp = inf.crop(3 * 128, 384, 128, 128).resize_bilinear(54, 54)
                canvas.blit_alpha(sp, sx - 27, sy - 48)

    ex, ey = g2s(16.0, 14.0, 0)
    canvas.blit_alpha(exp.crop(1 * 128, 1 * 128, 128, 128).resize_bilinear(132, 132), ex - 66, ey - 84)
    canvas.save_png(DOCS_DIR / "preview_stage2_battlefield.png")


def main() -> int:
    meta = json.loads((SPRITES_DIR / "atlases_meta.json").read_text(encoding="utf-8"))
    worlds = []
    for name in ("frontier_crossing.json", "twin_canyons.json", "delta_bastion.json"):
        data = json.loads((MAPS_DIR / name).read_text(encoding="utf-8"))
        sw = SimWorld(data)
        st = sw.stats()
        print(f"  [MAP] {st}")
        if st["dry_path_steps"] <= 0:
            print(f"  [FAIL] {name} has NO dry base-to-base path!")
            return 1
        worlds.append(sw)

    render_minimap_strip(worlds)
    render_stage2_isometric_preview(worlds[0], meta)
    print("Rendered docs/preview_stage2_maps.png and docs/preview_stage2_battlefield.png.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
