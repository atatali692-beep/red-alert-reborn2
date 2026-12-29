#!/usr/bin/env python3
"""
RED ALERT REBORN — Stage 3 Offline Combat & Tactical Orders Preview Generator.

Uses the real baked RGBA sprite atlases and Frontier Crossing map logic to produce
docs/preview_stage3_combat.png demonstrating:
  - Combined-arms formation (Aegis Vanguard tanks ranked ahead of Striker infantry)
  - Tactical order lines (move cyan, attack-move amber, queued waypoints, attack red)
  - Health bars + Veteran amber chevron (rank 1) + Elite gold diamond (rank 2)
  - Active rail-bolt/tracer bursts and fiery explosion composite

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


def blend_px(img: ImageRGBA, x: int, y: int, col: tuple[int, int, int, int]) -> None:
    if x < 0 or x >= img.w or y < 0 or y >= img.h:
        return
    sr, sg, sb, sa = col
    a = sa / 255.0
    idx = (y * img.w + x) * 4
    dr, dg, db, da = img.data[idx : idx + 4]
    img.data[idx] = clamp_u8(sr * a + dr * (1.0 - a))
    img.data[idx + 1] = clamp_u8(sg * a + dg * (1.0 - a))
    img.data[idx + 2] = clamp_u8(sb * a + db * (1.0 - a))
    img.data[idx + 3] = clamp_u8(max(da, sa))


def draw_line(
    img: ImageRGBA,
    x0: float,
    y0: float,
    x1: float,
    y1: float,
    col: tuple[int, int, int, int],
    thickness: int = 2,
) -> None:
    dx, dy = x1 - x0, y1 - y0
    steps = max(1, int(math.hypot(dx, dy) * 1.5))
    r = max(0, thickness // 2)
    for i in range(steps + 1):
        t = i / steps
        px, py = int(x0 + dx * t), int(y0 + dy * t)
        for oy in range(-r, r + 1):
            for ox in range(-r, r + 1):
                if ox * ox + oy * oy <= r * r + 1:
                    blend_px(img, px + ox, py + oy, col)


def draw_circle(
    img: ImageRGBA, cx: float, cy: float, radius: float, col: tuple[int, int, int, int]
) -> None:
    r = int(math.ceil(radius))
    for oy in range(-r, r + 1):
        for ox in range(-r, r + 1):
            if ox * ox + oy * oy <= radius * radius:
                blend_px(img, int(cx) + ox, int(cy) + oy, col)


def draw_ring_iso(
    img: ImageRGBA, cx: float, cy: float, rx: float, col: tuple[int, int, int, int]
) -> None:
    ry = rx * 0.5
    steps = max(36, int(rx * 6))
    for i in range(steps):
        ang = (i / steps) * math.tau
        px = cx + math.cos(ang) * rx
        py = cy + math.sin(ang) * ry
        draw_circle(img, px, py, 1.4, col)


def draw_health_bar(img: ImageRGBA, cx: int, cy: int, width: int, ratio: float) -> None:
    ratio = max(0.0, min(1.0, ratio))
    x0 = cx - width // 2
    draw_rect_solid(img, x0, cy, width, 6, (18, 18, 22, 230))
    bar_col = (56, 210, 114, 255) if ratio > 0.55 else ((246, 184, 42, 255) if ratio > 0.28 else (236, 62, 56, 255))
    fw = int((width - 2) * ratio)
    if fw > 0:
        draw_rect_solid(img, x0 + 1, cy + 1, fw, 4, bar_col)


def draw_veterancy_badge(img: ImageRGBA, cx: int, cy: int, rank: int) -> None:
    if rank >= 2:
        draw_circle(img, cx, cy, 6.2, (46, 28, 6, 240))
        for dy in range(-5, 6):
            span = 5 - abs(dy)
            for dx in range(-span, span + 1):
                blend_px(img, cx + dx, cy + dy, (255, 216, 46, 255))
    elif rank == 1:
        amber = (250, 184, 56, 255)
        dark = (36, 22, 6, 235)
        draw_line(img, cx - 5, cy + 3, cx, cy - 3, dark, 4)
        draw_line(img, cx, cy - 3, cx + 5, cy + 3, dark, 4)
        draw_line(img, cx - 4, cy + 2, cx, cy - 2, amber, 2)
        draw_line(img, cx, cy - 2, cx + 4, cy + 2, amber, 2)


def main() -> int:
    fc_data = json.loads((MAPS_DIR / "frontier_crossing.json").read_text(encoding="utf-8"))
    meta = json.loads((SPRITES_DIR / "atlases_meta.json").read_text(encoding="utf-8"))
    sw = SimWorld(fc_data)

    terrain = load_image_rgba(SPRITES_DIR / "terrain_atlas.png")
    ore = load_image_rgba(SPRITES_DIR / "ore_atlas.png")
    exp = load_image_rgba(SPRITES_DIR / "explosion_atlas.png")
    van = load_image_rgba(SPRITES_DIR / "vanguard_tank_atlas.png")
    iron = load_image_rgba(SPRITES_DIR / "ironclad_tank_atlas.png")
    inf = load_image_rgba(SPRITES_DIR / "infantry_atlas.png")
    sel_ring = terrain.crop(384, 192, 128, 64)

    W, H = 1280, 720
    canvas = ImageRGBA(W, H)
    draw_rect_solid(canvas, 0, 0, W, H, (28, 34, 26, 255))

    tile_cache = {k: terrain.crop(*v) for k, v in meta["terrain"]["tiles"].items()}

    def g2s(wx: float, wy: float, wz: float = 0.0) -> tuple[int, int]:
        cx, cy = 14.5, 16.0
        sx = (wx - wy - (cx - cy)) * 64.0 + W * 0.5
        sy = (wx + wy - (cx + cy)) * 32.0 - wz * 20.0 + H * 0.5
        return int(sx), int(sy)

    # 1. Terrain base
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

    # 2. Combined-arms scenario entities
    # Direction order in atlases: (SE, S, SW, W, NW, N, NE, E) => 0..7
    entities = [
        # Aegis Alliance advancing formation (selected)
        {"kind": "van", "pos": (11.2, 18.6), "dir": 6, "hp": 0.88, "sel": True, "rank": 2, "state": "attack", "tgt": (17.2, 13.4)},
        {"kind": "van", "pos": (12.8, 19.6), "dir": 6, "hp": 0.72, "sel": True, "rank": 1, "state": "attack_move", "goal": (16.5, 14.5), "queue": (19.0, 12.2)},
        {"kind": "inf_a", "pos": (10.2, 19.8), "dir": 6, "hp": 1.0, "sel": True, "rank": 1, "fire": True, "state": "move", "goal": (13.0, 17.5)},
        {"kind": "inf_a", "pos": (11.6, 20.6), "dir": 6, "hp": 0.94, "sel": True, "rank": 0, "fire": True, "state": "move", "goal": (14.2, 18.4)},
        {"kind": "inf_a", "pos": (12.4, 21.3), "dir": 6, "hp": 0.61, "sel": True, "rank": 0, "fire": False, "state": "move", "goal": (15.0, 19.0)},
        # Iron Pact defenders across the river
        {"kind": "iron", "pos": (17.2, 13.4), "dir": 2, "hp": 0.48, "sel": False, "rank": 1, "state": "idle"},
        {"kind": "iron", "pos": (18.8, 14.6), "dir": 2, "hp": 0.92, "sel": False, "rank": 0, "state": "idle"},
        {"kind": "inf_p", "pos": (16.4, 14.8), "dir": 2, "hp": 0.40, "sel": False, "rank": 0, "fire": True, "state": "idle"},
        {"kind": "inf_p", "pos": (17.6, 15.6), "dir": 2, "hp": 0.84, "sel": False, "rank": 0, "fire": True, "state": "idle"},
    ]

    # 3. Tactical order rings & lines (selected units only)
    for e in entities:
        if not e["sel"]:
            continue
        ox, oy = g2s(*e["pos"], sw.get_z(int(round(e["pos"][0])), int(round(e["pos"][1]))))
        if e["state"] == "attack":
            tx, ty = g2s(*e["tgt"], 0)
            draw_line(canvas, ox, oy, tx, ty, (245, 72, 66, 215), 2)
            draw_ring_iso(canvas, tx, ty, 32, (245, 72, 66, 210))
        elif e["state"] == "attack_move":
            gx, gy = g2s(*e["goal"], 0)
            draw_line(canvas, ox, oy, gx, gy, (250, 184, 56, 210), 2)
            draw_circle(canvas, gx, gy, 4.0, (250, 184, 56, 230))
            qx, qy = g2s(*e["queue"], 0)
            draw_line(canvas, gx, gy, qx, qy, (140, 235, 255, 165), 2)
            draw_circle(canvas, qx, qy, 3.5, (140, 235, 255, 195))
            draw_ring_iso(canvas, gx, gy, 24, (250, 184, 56, 195))
        elif e["state"] == "move":
            gx, gy = g2s(*e["goal"], 0)
            draw_line(canvas, ox, oy, gx, gy, (72, 216, 245, 185), 2)
            draw_circle(canvas, gx, gy, 3.0, (72, 216, 245, 210))

    # 4. Depth-sorted units + selection rings + health bars + veterancy badges
    entities.sort(key=lambda it: it["pos"][0] + it["pos"][1])
    for e in entities:
        wx, wy = e["pos"]
        sx, sy = g2s(wx, wy, sw.get_z(int(round(wx)), int(round(wy))))
        kind = e["kind"]
        if e["sel"]:
            rw = 96 if kind in ("van", "iron") else 42
            rh = rw // 2
            canvas.blit_alpha(sel_ring.resize_bilinear(rw, rh), sx - rw // 2, sy - rh // 2)
        if kind in ("van", "iron"):
            atlas = van if kind == "van" else iron
            sz = 136 if kind == "van" else 148
            col, row = e["dir"] % 4, e["dir"] // 4
            sp = atlas.crop(col * 256, row * 256, 256, 256).resize_bilinear(sz, sz)
            canvas.blit_alpha(sp, sx - sz // 2, sy - int(sz * 0.56))
            draw_health_bar(canvas, sx, sy - 54, 42, e["hp"])
            if e["rank"] > 0:
                draw_veterancy_badge(canvas, sx + 28, sy - 51, e["rank"])
        else:
            is_aegis = kind == "inf_a"
            row = (0 if is_aegis else 2) + (1 if e.get("fire") else 0)
            sp = inf.crop(e["dir"] * 128, row * 128, 128, 128).resize_bilinear(58, 58)
            canvas.blit_alpha(sp, sx - 29, sy - 52)
            draw_health_bar(canvas, sx, sy - 56, 24, e["hp"])
            if e["rank"] > 0:
                draw_veterancy_badge(canvas, sx + 18, sy - 53, e["rank"])

    # 5. Combat rail-bolt, tracers, and splash explosion on Iron Pact lead tank
    ax, ay = g2s(11.6, 18.2, 0)
    bx, by = g2s(16.9, 13.7, 0)
    draw_line(canvas, ax, ay - 22, (ax + bx) * 0.58, (ay + by) * 0.58 - 22, (82, 224, 255, 240), 3)
    draw_circle(canvas, (ax + bx) * 0.58, (ay + by) * 0.58 - 22, 4.0, (255, 255, 255, 255))

    ix, iy = g2s(10.5, 19.4, 0)
    jx, jy = g2s(15.6, 15.2, 0)
    draw_line(canvas, ix, iy - 18, ix + (jx - ix) * 0.35, iy + (jy - iy) * 0.35 - 18, (255, 220, 96, 240), 2)
    draw_line(canvas, ix + (jx - ix) * 0.52, iy + (jy - iy) * 0.52 - 18, ix + (jx - ix) * 0.72, iy + (jy - iy) * 0.72 - 18, (255, 220, 96, 235), 2)

    ex, ey = g2s(17.1, 13.5, 0)
    blast = exp.crop(2 * 128, 1 * 128, 128, 128).resize_bilinear(134, 134)
    canvas.blit_alpha(blast, ex - 67, ey - 84)

    out_path = DOCS_DIR / "preview_stage3_combat.png"
    canvas.save_png(out_path)
    print(f"Saved offline Stage 3 tactical composite -> {out_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
