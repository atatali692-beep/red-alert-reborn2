#!/usr/bin/env python3
"""
RED ALERT REBORN — Stage 6 Offline Composite Preview Generator.

Uses the real baked RGBA sprite atlases (including all 3 NEW Stage 6 buildings in
buildings_stage6_atlas.png: Radar Dome, Arc Lance Spire, and Iron Bunker Cannon)
and Frontier Crossing terrain data to produce docs/preview_stage6.png showing:
  - Aegis Tactical Radar Dome (radar_aegis) lighting up the base
  - Arc Lance Spire (spire_aegis) firing a crackling cyan arc beam at an enemy tank
  - Iron Pact Heavy Bunker Cannon (turret_pact) holding the north bridge flank
  - Visual HUD mockup overlay of the new 4-tab sidebar (Bld|Def|Inf|Veh),
    vertical segmented Power Meter, active ProgressBar, and live radar minimap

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


def draw_rect_alpha(
    img: ImageRGBA, x: int, y: int, w: int, h: int, col: tuple[int, int, int, int]
) -> None:
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(img.w, x + w), min(img.h, y + h)
    for py in range(y0, y1):
        for px in range(x0, x1):
            blend_px(img, px, py, col)


def draw_rect_outline(
    img: ImageRGBA, x: int, y: int, w: int, h: int, col: tuple[int, int, int, int]
) -> None:
    draw_rect_alpha(img, x, y, w, 1, col)
    draw_rect_alpha(img, x, y + h - 1, w, 1, col)
    draw_rect_alpha(img, x, y, 1, h, col)
    draw_rect_alpha(img, x + w - 1, y, 1, h, col)


def draw_arc_beam(
    img: ImageRGBA, x0: int, y0: int, x1: int, y1: int
) -> None:
    mx = (x0 + x1) // 2
    my = (y0 + y1) // 2
    dx = x1 - x0
    dy = y1 - y0
    ln = max(1.0, math.hypot(dx, dy))
    nx, ny = -dy / ln, dx / ln
    p1 = (int(x0 + dx * 0.28 + nx * 9), int(y0 + dy * 0.28 + ny * 9))
    p2 = (int(mx - nx * 11), int(my - ny * 11))
    p3 = (int(x0 + dx * 0.74 + nx * 7), int(y0 + dy * 0.74 + ny * 7))

    draw_line(img, x0, y0, x1, y1, (34, 211, 238, 128), 8)
    draw_line(img, x0, y0, x1, y1, (224, 252, 255, 255), 3)
    pts = [(x0, y0), p1, p2, p3, (x1, y1)]
    for i in range(len(pts) - 1):
        draw_line(img, pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], (103, 232, 249, 230), 2)
    draw_circle(img, x0, y0, 11.0, (34, 211, 238, 220))
    draw_circle(img, x0, y0, 5.0, (255, 255, 255, 255))


def main() -> int:
    fc_data = json.loads((MAPS_DIR / "frontier_crossing.json").read_text(encoding="utf-8"))
    meta = json.loads((SPRITES_DIR / "atlases_meta.json").read_text(encoding="utf-8"))
    sw = SimWorld(fc_data)

    terrain = load_image_rgba(SPRITES_DIR / "terrain_atlas.png")
    ore = load_image_rgba(SPRITES_DIR / "ore_atlas.png")
    buildings = load_image_rgba(SPRITES_DIR / "buildings_atlas.png")
    buildings_s6 = load_image_rgba(SPRITES_DIR / "buildings_stage6_atlas.png")
    van = load_image_rgba(SPRITES_DIR / "vanguard_tank_atlas.png")
    iron = load_image_rgba(SPRITES_DIR / "ironclad_tank_atlas.png")
    expl = load_image_rgba(SPRITES_DIR / "explosion_atlas.png")
    tile_cache = {k: terrain.crop(*v) for k, v in meta["terrain"]["tiles"].items()}
    bmeta = meta["buildings"]["buildings"]
    s6meta = meta["buildings_stage6"]["buildings"]

    W, H = 1280, 720
    canvas = ImageRGBA(W, H)
    draw_rect_solid(canvas, 0, 0, W, H, (14, 18, 24, 255))

    def g2s(wx: float, wy: float, wz: float = 0.0) -> tuple[int, int]:
        cx, cy = 14.5, 16.0
        sx = (wx - wy - (cx - cy)) * 56.0 + W * 0.40
        sy = (wx + wy - (cx + cy)) * 28.0 - wz * 18.0 + H * 0.56
        return int(sx), int(sy)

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

    # 2. Range rings for Arc Lance Spire (cyan) and Iron Bunker Cannon (orange)
    sx_sp, sy_sp = g2s(11.0, 18.0, 0)
    draw_ring_iso(canvas, sx_sp, sy_sp, 5.2 * 64.0, (34, 211, 238, 112))
    sx_bk, sy_bk = g2s(18.6, 11.4, 0)
    draw_ring_iso(canvas, sx_bk, sy_bk, 4.0 * 64.0, (251, 146, 60, 108))

    # 3. Depth-sorted Stage 6 buildings + tanks across the river crossing
    items = [
        {"depth": 7.5 + 21.0, "kind": "bld", "atlas": "b", "style": "hq_aegis", "pos": (7.5, 21.0), "scale": 0.72, "hp": 1.0},
        {"depth": 8.0 + 17.5, "kind": "bld", "atlas": "s6", "style": "radar_aegis", "pos": (8.0, 17.5), "scale": 0.68, "hp": 1.0},
        {"depth": 11.0 + 18.0, "kind": "bld", "atlas": "s6", "style": "spire_aegis", "pos": (11.0, 18.0), "scale": 0.50, "hp": 0.96},
        {"depth": 10.6 + 21.0, "kind": "van", "pos": (10.6, 21.0), "dir": 6, "hp": 0.92},
        {"depth": 14.5 + 15.2, "kind": "iron", "pos": (14.5, 15.2), "dir": 2, "hp": 0.44},
        {"depth": 18.6 + 11.4, "kind": "bld", "atlas": "s6", "style": "turret_pact", "pos": (18.6, 11.4), "scale": 0.50, "hp": 0.88},
        {"depth": 20.8 + 10.6, "kind": "bld", "atlas": "b", "style": "barracks_pact", "pos": (20.8, 10.6), "scale": 0.76, "hp": 1.0},
    ]
    items.sort(key=lambda it: it["depth"])

    for it in items:
        sx, sy = g2s(*it["pos"], 0)
        if it["kind"] == "bld":
            use_s6 = it["atlas"] == "s6"
            entry = (s6meta if use_s6 else bmeta)[it["style"]]
            atlas_img = buildings_s6 if use_s6 else buildings
            sp = atlas_img.crop(*entry["rect"])
            dw = int(entry["rect"][2] * it["scale"])
            dh = int(entry["rect"][3] * it["scale"])
            ax, ay = entry["anchor"]
            sp = sp.resize_bilinear(dw, dh)
            canvas.blit_alpha(sp, sx - int(dw * ax), sy - int(dh * ay))
            if it["hp"] < 0.99:
                draw_health_bar(canvas, sx, sy - int(dh * 0.76), 54, it["hp"])
        elif it["kind"] == "van":
            col, row = it["dir"] % 4, it["dir"] // 4
            sp = van.crop(col * 256, row * 256, 256, 256).resize_bilinear(122, 122)
            canvas.blit_alpha(sp, sx - 61, sy - 68)
            draw_health_bar(canvas, sx, sy - 46, 40, it["hp"])
        else:
            col, row = it["dir"] % 4, it["dir"] // 4
            sp = iron.crop(col * 256, row * 256, 256, 256).resize_bilinear(130, 130)
            canvas.blit_alpha(sp, sx - 65, sy - 74)
            draw_health_bar(canvas, sx, sy - 50, 42, it["hp"])

    # 4. Arc Lance Spire crackling beam striking the Ironclad tank
    ex, ey = g2s(14.5, 15.2, 0)
    muzzle_sp = (sx_sp + 2, sy_sp - 122)
    impact_sp = (ex - 6, ey - 22)
    draw_arc_beam(canvas, muzzle_sp[0], muzzle_sp[1], impact_sp[0], impact_sp[1])
    burst = expl.crop(2 * 128, 0, 128, 128).resize_bilinear(86, 86)
    canvas.blit_alpha(burst, impact_sp[0] - 43, impact_sp[1] - 48)

    # 5. Iron Bunker Cannon firing fiery shell across the bridge flank
    muzzle_bk = (sx_bk - 48, sy_bk - 54)
    shell_pos = (muzzle_bk[0] - 88, muzzle_bk[1] + 54)
    draw_circle(canvas, muzzle_bk[0], muzzle_bk[1], 10.0, (251, 146, 60, 220))
    draw_circle(canvas, shell_pos[0], shell_pos[1], 5.5, (254, 215, 170, 255))
    draw_line(canvas, muzzle_bk[0], muzzle_bk[1], shell_pos[0], shell_pos[1], (249, 115, 22, 130), 3)

    # 6. Minimal HUD schematic overlay (top strip, bottom-left minimap, right 4-tab sidebar + power meter)
    draw_rect_alpha(canvas, 12, 10, W - 24, 42, (16, 22, 30, 216))
    draw_rect_outline(canvas, 12, 10, W - 24, 42, (74, 96, 120, 230))

    # Right sidebar + vertical segmented power meter
    px, py, pw, ph = W - 252, 66, 18, 390
    draw_rect_alpha(canvas, px, py, pw, ph, (14, 18, 24, 235))
    draw_rect_outline(canvas, px, py, pw, ph, (82, 102, 124, 255))
    segs = 12
    gap = 3
    seg_h = (ph - 8 - gap * (segs - 1)) // segs
    for i in range(segs):
        sy_s = py + ph - 4 - seg_h - i * (seg_h + gap)
        col = (46, 218, 112, 255) if i < 9 else (40, 50, 62, 195)
        draw_rect_alpha(canvas, px + 4, sy_s, pw - 8, seg_h, col)
    # Drain marker line
    drain_y = py + ph - int(ph * 0.52)
    draw_rect_alpha(canvas, px + 1, drain_y, pw - 2, 2, (255, 246, 208, 245))

    sx_bar, sy_bar, sw_bar, sh_bar = W - 226, 66, 214, 390
    draw_rect_alpha(canvas, sx_bar, sy_bar, sw_bar, sh_bar, (16, 22, 30, 228))
    draw_rect_outline(canvas, sx_bar, sy_bar, sw_bar, sh_bar, (74, 96, 120, 235))
    # 4 tabs (Def highlighted active)
    tw = (sw_bar - 16 - 9) // 4
    for ti in range(4):
        tx_t = sx_bar + 8 + ti * (tw + 3)
        bg = (42, 104, 138, 245) if ti == 1 else (34, 44, 58, 230)
        draw_rect_alpha(canvas, tx_t, sy_bar + 8, tw, 36, bg)
        draw_rect_outline(canvas, tx_t, sy_bar + 8, tw, 36, (94, 132, 162, 235))
    # Active ProgressBar (68% cyan)
    draw_rect_alpha(canvas, sx_bar + 10, sy_bar + 64, sw_bar - 20, 12, (24, 30, 38, 255))
    draw_rect_alpha(canvas, sx_bar + 11, sy_bar + 65, int((sw_bar - 22) * 0.68), 10, (56, 189, 248, 255))
    # Defense build buttons
    for bi in range(2):
        by_b = sy_bar + 92 + bi * 50
        draw_rect_alpha(canvas, sx_bar + 10, by_b, sw_bar - 20, 42, (36, 48, 62, 235))
        draw_rect_outline(canvas, sx_bar + 10, by_b, sw_bar - 20, 42, (86, 118, 146, 220))

    # Bottom-left active Radar Dome minimap
    mx, my, msz = 14, H - 170, 156
    draw_rect_alpha(canvas, mx, my, msz, msz, (12, 22, 26, 240))
    for gy in range(sw.h):
        for gx in range(sw.w):
            t = sw.terrain[gy * sw.w + gx]
            if t == T_WATER:
                mc = (30, 98, 148, 240)
            elif t == T_ORE:
                mc = (224, 174, 46, 240)
            elif t == T_ROAD:
                mc = (112, 112, 114, 240)
            elif t == T_CLIFF:
                mc = (106, 96, 86, 240)
            else:
                mc = (58, 86, 50, 235)
            rx = mx + int(gx * msz / sw.w)
            ry = my + int(gy * msz / sw.h)
            draw_rect_solid(canvas, rx, ry, 5, 5, mc)
    # Player (blue) and Enemy (red) radar blips
    for bx, by in [(7, 21), (8, 17), (11, 18)]:
        draw_rect_solid(canvas, mx + int(bx * msz / sw.w) - 2, my + int(by * msz / sw.h) - 2, 6, 6, (82, 158, 255, 255))
    for ex_b, ey_b in [(19, 11), (21, 10), (23, 6)]:
        draw_rect_solid(canvas, mx + int(ex_b * msz / sw.w) - 2, my + int(ey_b * msz / sw.h) - 2, 6, 6, (244, 66, 60, 255))
    draw_rect_outline(canvas, mx, my, msz, msz, (96, 176, 212, 255))

    out_path = DOCS_DIR / "preview_stage6.png"
    canvas.save_png(out_path)
    print(f"Saved offline Stage 6 composite -> {out_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
