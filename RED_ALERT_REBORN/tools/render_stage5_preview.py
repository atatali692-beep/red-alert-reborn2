#!/usr/bin/env python3
"""
RED ALERT REBORN — Stage 5 Offline Composite Preview Generator.

Uses the real baked RGBA sprite atlases (including the 3 NEW dedicated Row-3
Aegis Alliance buildings: Ore Refinery, War Factory, and Rail Defense Turret)
and Frontier Crossing map logic to produce docs/preview_stage5.png showing:
  - Dedicated Ore Refinery (zero tint), War Factory (zero tint), and Rail Defense Turret
  - Active Rail Defense Turret range ellipse + firing cyan rail bolt at enemy tank
  - Isometric 3-state Fog of War overlay (VISIBLE base, EXPLORED margin, UNEXPLORED shroud)
  - Harvester approaching Refinery with cargo bar & tactical HP bars

IMPORTANT: OFFLINE PIPELINE COMPOSITE PREVIEW — NOT a live Godot runtime screenshot.
"""

from __future__ import annotations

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
from bake_isometric_assets import ImageRGBA, load_image_rgba  # noqa: E402
from render_stage2_previews import (  # noqa: E402
    DIR_NE,
    DIR_NW,
    DIR_SE,
    DIR_SW,
    T_BRIDGE,
    T_CLIFF,
    T_DIRT,
    T_GRASS,
    T_ORE,
    T_RAMP,
    T_ROAD,
    T_WATER,
    SimWorld,
    draw_rect_solid,
)
from render_stage3_preview import (  # noqa: E402
    blend_px,
    draw_circle,
    draw_health_bar,
    draw_line,
    draw_ring_iso,
)


def fill_diamond_alpha(
    img: ImageRGBA, cx: int, cy: int, hw: int, hh: int, col: tuple[int, int, int, int]
) -> None:
    y0 = max(0, cy - hh)
    y1 = min(img.h - 1, cy + hh)
    for py in range(y0, y1 + 1):
        dy = abs(py - cy) / max(1.0, float(hh))
        span = int(round((1.0 - dy) * hw))
        x0 = max(0, cx - span)
        x1 = min(img.w - 1, cx + span)
        for px in range(x0, x1 + 1):
            blend_px(img, px, py, col)


def main() -> int:
    fc_data = json.loads((MAPS_DIR / "frontier_crossing.json").read_text(encoding="utf-8"))
    meta = json.loads((SPRITES_DIR / "atlases_meta.json").read_text(encoding="utf-8"))
    sw = SimWorld(fc_data)

    terrain = load_image_rgba(SPRITES_DIR / "terrain_atlas.png")
    ore = load_image_rgba(SPRITES_DIR / "ore_atlas.png")
    buildings = load_image_rgba(SPRITES_DIR / "buildings_atlas.png")
    harv = load_image_rgba(SPRITES_DIR / "harvester_atlas.png")
    van = load_image_rgba(SPRITES_DIR / "vanguard_tank_atlas.png")
    iron = load_image_rgba(SPRITES_DIR / "ironclad_tank_atlas.png")
    expl = load_image_rgba(SPRITES_DIR / "explosion_atlas.png")
    tile_cache = {k: terrain.crop(*v) for k, v in meta["terrain"]["tiles"].items()}
    bmeta = meta["buildings"]["buildings"]

    W, H = 1280, 720
    canvas = ImageRGBA(W, H)
    draw_rect_solid(canvas, 0, 0, W, H, (12, 16, 22, 255))

    def g2s(wx: float, wy: float, wz: float = 0.0) -> tuple[int, int]:
        cx, cy = 11.2, 22.0
        sx = (wx - wy - (cx - cy)) * 64.0 + W * 0.48
        sy = (wx + wy - (cx + cy)) * 32.0 - wz * 20.0 + H * 0.56
        return int(sx), int(sy)

    # Fog state helper: 0=UNEXPLORED, 1=EXPLORED, 2=VISIBLE
    vision_sources = [
        (6.0, 23.0, 9.0),
        (11.0, 19.0, 7.2),  # Rail Defense Turret
        (13.2, 23.8, 6.2),  # Ore Refinery
        (8.8, 20.8, 6.2),   # War Factory
    ]

    def fog_state(wx: float, wy: float) -> int:
        best = 0
        for vx, vy, vr in vision_sources:
            d = math.hypot(wx - vx, wy - vy)
            if d <= vr - 1.2:
                return 2
            if d <= vr + 2.0:
                best = 1
        return best

    # 1. Terrain pass
    for y in range(sw.h):
        for x in range(sw.w):
            sx, sy = g2s(x, y, sw.get_z(x, y))
            if sx < -140 or sx > W + 140 or sy < -100 or sy > H + 120:
                continue
            idx = y * sw.w + x
            t, v = sw.terrain[idx], sw.vseed[idx]
            if t == T_GRASS:
                key = "grass_wild" if v % 5 == 0 else ("grass_b" if v % 5 <= 2 else "grass_a")
            elif t == T_DIRT:
                key = ("dirt_edge", "dirt_patch_a", "dirt_patch_b")[v % 3]
            elif t == T_ROAD:
                rm = sw.road[idx]
                ne, se = bool(rm & DIR_NE), bool(rm & DIR_SE)
                sw_b, nw = bool(rm & DIR_SW), bool(rm & DIR_NW)
                cnt = ne + se + sw_b + nw
                if cnt >= 3:
                    key = "road_cross"
                elif ne and se:
                    key = "road_curve_ne_se"
                elif se and sw_b:
                    key = "road_curve_se_sw"
                elif sw_b and nw:
                    key = "road_curve_sw_nw"
                elif nw and ne:
                    key = "road_curve_nw_ne"
                elif ne or sw_b:
                    key = "road_nw_se"
                else:
                    key = "road_ne_sw"
            elif t == T_WATER:
                key = "water_a" if (x + y) % 2 == 0 else "water_b"
            elif t == T_BRIDGE:
                key = "bridge_nw_se"
            elif t == T_CLIFF:
                key = "cliff_rock"
            elif t == T_RAMP:
                key = "ramp_nw_se"
            else:
                key = "ore_ground"

            canvas.blit_alpha(tile_cache[key], sx - 64, sy - 32)
            if t == T_WATER:
                sm = sw.shore[idx]
                if sm & DIR_NE:
                    canvas.blit_alpha(tile_cache["shore_ne"], sx - 64, sy - 32)
                if sm & DIR_SE:
                    canvas.blit_alpha(tile_cache["shore_se"], sx - 64, sy - 32)
                if sm & DIR_SW:
                    canvas.blit_alpha(tile_cache["shore_sw"], sx - 64, sy - 32)
                if sm & DIR_NW:
                    canvas.blit_alpha(tile_cache["shore_nw"], sx - 64, sy - 32)
            elif t == T_ORE:
                st = min(3, max(0, sw.ore[idx] // 260))
                sp = ore.crop(st * 128, 0, 128, 128).resize_bilinear(92, 92)
                canvas.blit_alpha(sp, sx - 46, sy - 68)

    # 2. Turret firing range ring
    tx, ty = g2s(11.0, 19.0, 0)
    draw_ring_iso(canvas, tx, ty, 5.4 * 64.0, (56, 189, 248, 118))

    # 3. Depth-sorted dedicated buildings & combat units (ZERO tints!)
    items = [
        {"depth": 6.0 + 23.0, "kind": "bld", "style": "hq_aegis", "pos": (6.0, 23.0), "scale": 0.88, "hp": 1.0},
        {"depth": 2.5 + 26.5, "kind": "bld", "style": "power_aegis", "pos": (2.5, 26.5), "scale": 0.84, "hp": 1.0},
        {"depth": 8.6 + 20.6, "kind": "bld", "style": "factory_aegis", "pos": (8.6, 20.6), "scale": 0.90, "hp": 1.0},
        {"depth": 13.2 + 23.8, "kind": "bld", "style": "refinery_aegis", "pos": (13.2, 23.8), "scale": 0.92, "hp": 1.0},
        {"depth": 11.0 + 19.0, "kind": "bld", "style": "turret_aegis", "pos": (11.0, 19.0), "scale": 0.56, "hp": 0.94},
        {"depth": 14.3 + 25.4, "kind": "harv", "pos": (14.3, 25.4), "dir": 4, "hp": 0.96, "cargo": 0.78},
        {"depth": 9.8 + 23.2, "kind": "van", "pos": (9.8, 23.2), "dir": 6, "hp": 1.0},
        {"depth": 14.2 + 16.4, "kind": "iron", "pos": (14.2, 16.4), "dir": 2, "hp": 0.62},
    ]
    items.sort(key=lambda it: it["depth"])

    for it in items:
        sx, sy = g2s(*it["pos"], 0)
        if it["kind"] == "bld":
            entry = bmeta[it["style"]]
            sp = buildings.crop(*entry["rect"])
            dw = int(entry["rect"][2] * it["scale"])
            dh = int(entry["rect"][3] * it["scale"])
            ax, ay = entry["anchor"]
            sp = sp.resize_bilinear(dw, dh)
            canvas.blit_alpha(sp, sx - int(dw * ax), sy - int(dh * ay))
            if it["hp"] < 0.99:
                draw_health_bar(canvas, sx, sy - int(dh * 0.72), 54, it["hp"])
        elif it["kind"] == "harv":
            col, row = it["dir"] % 4, it["dir"] // 4
            sp = harv.crop(col * 256, row * 256, 256, 256).resize_bilinear(144, 144)
            canvas.blit_alpha(sp, sx - 72, sy - 80)
            draw_health_bar(canvas, sx, sy - 54, 42, it["hp"])
            draw_rect_solid(canvas, sx - 21, sy - 47, 42, 5, (20, 18, 10, 230))
            draw_rect_solid(canvas, sx - 20, sy - 46, int(40 * it["cargo"]), 3, (245, 198, 56, 255))
        elif it["kind"] == "van":
            col, row = it["dir"] % 4, it["dir"] // 4
            sp = van.crop(col * 256, row * 256, 256, 256).resize_bilinear(128, 128)
            canvas.blit_alpha(sp, sx - 64, sy - 72)
            draw_health_bar(canvas, sx, sy - 48, 40, it["hp"])
        else:
            col, row = it["dir"] % 4, it["dir"] // 4
            sp = iron.crop(col * 256, row * 256, 256, 256).resize_bilinear(136, 136)
            canvas.blit_alpha(sp, sx - 68, sy - 76)
            draw_health_bar(canvas, sx, sy - 52, 42, it["hp"])

    # 4. Rail bolt firing from Rail Defense Turret to enemy Ironclad tank + small impact flash
    ex, ey = g2s(14.2, 16.4, 0)
    muzzle = (tx + 16, ty - 52)
    impact = (ex - 8, ey - 24)
    draw_line(canvas, muzzle[0], muzzle[1], impact[0], impact[1], (56, 189, 248, 220), 4)
    draw_line(canvas, muzzle[0], muzzle[1], impact[0], impact[1], (235, 250, 255, 255), 2)
    draw_circle(canvas, muzzle[0], muzzle[1], 10.0, (125, 211, 252, 210))
    burst = expl.crop(2 * 128, 0, 128, 128).resize_bilinear(82, 82)
    canvas.blit_alpha(burst, impact[0] - 41, impact[1] - 46)

    # 5. Isometric 3-state Fog of War shroud overlay
    for y in range(sw.h):
        for x in range(sw.w):
            st = fog_state(x, y)
            if st == 2:
                continue
            sx, sy = g2s(x, y, sw.get_z(x, y))
            if sx < -80 or sx > W + 80 or sy < -50 or sy > H + 50:
                continue
            col = (5, 8, 14, 216) if st == 0 else (8, 12, 20, 108)
            fill_diamond_alpha(canvas, sx, sy, 66, 34, col)

    out_path = DOCS_DIR / "preview_stage5.png"
    canvas.save_png(out_path)
    print(f"Saved offline Stage 5 composite -> {out_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
