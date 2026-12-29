#!/usr/bin/env python3
"""
RED ALERT REBORN — Stage 4 Offline Economy, Base Placement & Harvester Preview Generator.

Uses the real baked RGBA sprite atlases and Frontier Crossing map logic to produce
docs/preview_stage4_economy.png demonstrating:
  - Aegis Command Hub, Arc Reactor, Barracks, and tinted Ore Refinery base layout
  - Valid isometric building placement ghost (build_grid_ok diamonds + cyan build-radius arc)
  - Active Ore Harvester returning from golden ore field with cargo bar
  - Minimalist dark translucent RA2-style right-edge sidebar mock frame (visual context only)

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
from bake_isometric_assets import ImageRGBA, clamp_u8, load_image_rgba  # noqa: E402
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
from render_stage3_preview import blend_px, draw_circle, draw_health_bar, draw_line, draw_ring_iso  # noqa: E402


def tint_image(img: ImageRGBA, rgb_mult: tuple[float, float, float]) -> ImageRGBA:
    out = ImageRGBA(img.w, img.h)
    rm, gm, bm = rgb_mult
    for i in range(0, len(img.data), 4):
        out.data[i] = clamp_u8(img.data[i] * rm)
        out.data[i + 1] = clamp_u8(img.data[i + 1] * gm)
        out.data[i + 2] = clamp_u8(img.data[i + 2] * bm)
        out.data[i + 3] = img.data[i + 3]
    return out


def draw_rect_alpha(img: ImageRGBA, x: int, y: int, w: int, h: int, col: tuple[int, int, int, int]) -> None:
    for py in range(max(0, y), min(img.h, y + h)):
        for px in range(max(0, x), min(img.w, x + w)):
            blend_px(img, px, py, col)


def draw_rect_border(img: ImageRGBA, x: int, y: int, w: int, h: int, col: tuple[int, int, int, int]) -> None:
    draw_rect_alpha(img, x, y, w, 2, col)
    draw_rect_alpha(img, x, y + h - 2, w, 2, col)
    draw_rect_alpha(img, x, y, 2, h, col)
    draw_rect_alpha(img, x + w - 2, y, 2, h, col)


def main() -> int:
    fc_data = json.loads((MAPS_DIR / "frontier_crossing.json").read_text(encoding="utf-8"))
    meta = json.loads((SPRITES_DIR / "atlases_meta.json").read_text(encoding="utf-8"))
    sw = SimWorld(fc_data)

    terrain = load_image_rgba(SPRITES_DIR / "terrain_atlas.png")
    ore = load_image_rgba(SPRITES_DIR / "ore_atlas.png")
    buildings = load_image_rgba(SPRITES_DIR / "buildings_atlas.png")
    harv = load_image_rgba(SPRITES_DIR / "harvester_atlas.png")
    van = load_image_rgba(SPRITES_DIR / "vanguard_tank_atlas.png")
    tile_cache = {k: terrain.crop(*v) for k, v in meta["terrain"]["tiles"].items()}
    bmeta = meta["buildings"]["buildings"]

    W, H = 1280, 720
    canvas = ImageRGBA(W, H)
    draw_rect_solid(canvas, 0, 0, W, H, (28, 34, 26, 255))

    def g2s(wx: float, wy: float, wz: float = 0.0) -> tuple[int, int]:
        cx, cy = 9.5, 22.8
        sx = (wx - wy - (cx - cy)) * 64.0 + W * 0.45
        sy = (wx + wy - (cx + cy)) * 32.0 - wz * 20.0 + H * 0.52
        return int(sx), int(sy)

    # 1. Terrain pass
    for y in range(sw.h):
        for x in range(sw.w):
            sx, sy = g2s(x, y, sw.get_z(x, y))
            if sx < -140 or sx > W + 140 or sy < -100 or sy > H + 120:
                continue
            idx = y * sw.w + x
            t, z, v = sw.terrain[idx], sw.elev[idx], sw.vseed[idx]
            if t == T_GRASS:
                key = "grass_wild" if v % 5 == 0 else ("grass_b" if v % 5 <= 2 else "grass_a")
            elif t == T_DIRT:
                key = ("dirt_edge", "dirt_patch_a", "dirt_patch_b")[v % 3]
            elif t == T_ROAD:
                rm = sw.road[idx]
                ne, se, sw_b, nw = bool(rm & DIR_NE), bool(rm & DIR_SE), bool(rm & DIR_SW), bool(rm & DIR_NW)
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
                canvas.blit_alpha(ore.crop(st * 128, 0, 128, 128).resize_bilinear(92, 92), sx - 46, sy - 68)

    # 2. Build-radius perimeter around Command Hub + valid 3x2 War Factory ghost
    hub_cx, hub_cy = g2s(6.0, 23.0, 0)
    draw_ring_iso(canvas, hub_cx, hub_cy, 7.0 * 64.0, (90, 218, 255, 110))
    ok_tile = tile_cache["build_grid_ok"]
    for dy in range(2):
        for dx in range(3):
            gx, gy = g2s(11 + dx, 19 + dy, 0)
            canvas.blit_alpha(ok_tile, gx - 64, gy - 32)

    # Barracks rally line
    bx, by = g2s(9.5, 24.5, 0)
    rx, ry = g2s(12.2, 21.8, 0)
    draw_line(canvas, bx, by, rx, ry, (82, 228, 250, 185), 2)
    draw_circle(canvas, rx, ry, 5.0, (82, 228, 250, 230))

    # 3. Depth-sorted base buildings & harvester/tank units
    items = [
        {"depth": 6.0 + 23.0, "kind": "bld", "style": "hq_aegis", "pos": (6.0, 23.0), "scale": 0.88, "hp": 1.0, "tint": None},
        {"depth": 2.5 + 26.5, "kind": "bld", "style": "power_aegis", "pos": (2.5, 26.5), "scale": 0.86, "hp": 1.0, "tint": None},
        {"depth": 9.5 + 24.5, "kind": "bld", "style": "barracks_aegis", "pos": (9.5, 24.5), "scale": 0.86, "hp": 0.72, "tint": None},
        {"depth": 13.0 + 24.5, "kind": "bld", "style": "hq_aegis", "pos": (13.0, 24.5), "scale": 0.74, "hp": 1.0, "tint": (0.98, 0.86, 0.56)},
        {"depth": 13.6 + 26.0, "kind": "harv", "pos": (13.8, 26.0), "dir": 4, "hp": 0.96, "cargo": 0.82},
        {"depth": 8.8 + 20.8, "kind": "van", "pos": (8.8, 20.8), "dir": 6, "hp": 1.0},
    ]
    items.sort(key=lambda it: it["depth"])

    for it in items:
        sx, sy = g2s(*it["pos"], 0)
        if it["kind"] == "bld":
            entry = bmeta[it["style"]]
            sp = buildings.crop(*entry["rect"])
            if it["tint"] is not None:
                sp = tint_image(sp, it["tint"])
            dw = int(entry["rect"][2] * it["scale"])
            dh = int(entry["rect"][3] * it["scale"])
            ax, ay = entry["anchor"]
            sp = sp.resize_bilinear(dw, dh)
            canvas.blit_alpha(sp, sx - int(dw * ax), sy - int(dh * ay))
            if it["hp"] < 0.99:
                draw_health_bar(canvas, sx, sy - int(dh * 0.68), 84, it["hp"])
                # Pulsing repair cross
                draw_line(canvas, sx - 6, sy - int(dh * 0.76), sx + 6, sy - int(dh * 0.76), (250, 214, 56, 240), 3)
                draw_line(canvas, sx, sy - int(dh * 0.76) - 6, sx, sy - int(dh * 0.76) + 6, (250, 214, 56, 240), 3)
        elif it["kind"] == "harv":
            col, row = it["dir"] % 4, it["dir"] // 4
            sp = harv.crop(col * 256, row * 256, 256, 256).resize_bilinear(152, 152)
            canvas.blit_alpha(sp, sx - 76, sy - 85)
            draw_health_bar(canvas, sx, sy - 54, 44, it["hp"])
            # Amber ore cargo bar under HP bar
            draw_rect_solid(canvas, sx - 22, sy - 47, 44, 5, (20, 18, 10, 230))
            draw_rect_solid(canvas, sx - 21, sy - 46, int(42 * it["cargo"]), 3, (245, 198, 56, 255))
        else:
            col, row = it["dir"] % 4, it["dir"] // 4
            sp = van.crop(col * 256, row * 256, 256, 256).resize_bilinear(136, 136)
            canvas.blit_alpha(sp, sx - 68, sy - 76)
            draw_health_bar(canvas, sx, sy - 52, 42, it["hp"])

    # 4. Minimalist right-edge Production Sidebar mock outline
    sb_x, sb_y, sb_w, sb_h = W - 214, 66, 202, 332
    draw_rect_alpha(canvas, sb_x, sb_y, sb_w, sb_h, (18, 22, 28, 210))
    draw_rect_border(canvas, sb_x, sb_y, sb_w, sb_h, (76, 118, 152, 235))
    # Tabs row (Bld / Inf / Veh)
    for ti in range(3):
        tx = sb_x + 8 + ti * 63
        col = (38, 92, 146, 230) if ti == 0 else (34, 40, 48, 220)
        draw_rect_alpha(canvas, tx, sb_y + 8, 59, 44, col)
        draw_rect_border(canvas, tx, sb_y + 8, 59, 44, (110, 150, 184, 210))
    # 4 item slots (active Factory highlighted)
    for si in range(4):
        iy = sb_y + 72 + si * 52
        col = (44, 112, 84, 220) if si == 3 else (36, 44, 52, 215)
        draw_rect_alpha(canvas, sb_x + 10, iy, sb_w - 20, 44, col)
        draw_rect_border(canvas, sb_x + 10, iy, sb_w - 20, 44, (108, 140, 168, 205))
    # Bottom Cancel bar
    draw_rect_alpha(canvas, sb_x + 10, sb_y + sb_h - 52, sb_w - 20, 42, (112, 42, 42, 220))
    draw_rect_border(canvas, sb_x + 10, sb_y + sb_h - 52, sb_w - 20, 42, (186, 90, 90, 220))

    out_path = DOCS_DIR / "preview_stage4_economy.png"
    canvas.save_png(out_path)
    print(f"Saved offline Stage 4 economy composite -> {out_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
