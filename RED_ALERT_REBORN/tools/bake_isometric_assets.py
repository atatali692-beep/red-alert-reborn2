#!/usr/bin/env python3
"""
RED ALERT REBORN — Offline 2D Dimetric Sprite-Baking & Atlas Pipeline (Stage 1).

Zero external pip dependencies: uses Python 3.11 stdlib (zlib, struct, hashlib,
math, collections) + ImageMagick `convert` for JPEG decoding.

Produces inside RED_ALERT_REBORN/assets/sprites/:
  1. terrain_atlas.png        512x256 RGBA  (12 temperate 128x64 dimetric tiles + 4 swatches)
  2. ore_atlas.png            512x128 RGBA  (4 frames: high, medium, low, rich ore crystals)
  3. buildings_atlas.png     1024x1024 RGBA (5 original painted buildings)
  4. explosion_atlas.png      512x512 RGBA  (16 animated frames, auto black/white keyed per cell)
  5. vanguard_tank_atlas.png 1024x512 RGBA  (8 exact compass directions, 256x256 HD painted cells)
  6. ironclad_tank_atlas.png 1024x512 RGBA  (8 exact compass directions, 256x256 HD painted cells)
  7. harvester_atlas.png     1024x512 RGBA  (8 exact compass directions, 256x256 HD painted cells)
  8. infantry_atlas.png      1024x512 RGBA  (2 infantry x 8 dirs x 2 HD painted anim rows + fire flash)
  9. atlases_meta.json                      (Exact frame rects, anchors, cell sizes for Godot)

Also writes:
  - RED_ALERT_REBORN/assets/assets_manifest.json (Full license metadata + SHA-256 hashes)
  - docs/preview_stage1_battlefield.png          (Offline composite preview — NOT a Godot screenshot)
"""

from __future__ import annotations

import collections
import hashlib
import json
import math
import struct
import subprocess
import time
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REPO_ROOT = ROOT.parent
SRC_DIR = ROOT / "assets" / "source"
OUT_DIR = ROOT / "assets" / "sprites"
MANIFEST_PATH = ROOT / "assets" / "assets_manifest.json"
META_PATH = OUT_DIR / "atlases_meta.json"
PREVIEW_PATH = REPO_ROOT / "docs" / "preview_stage1_battlefield.png"

# Standard world-angle index order (0..7, step 45 deg, starting at +X / screen SE):
#   0: SE (+x,  0)     4: NW (-x,  0)
#   1:  S (+x, +y)     5:  N (-x, -y)
#   2: SW ( 0, +y)     6: NE ( 0, -y)
#   3:  W (-x, +y)     7:  E (+x, -y)
DIR8_ORDER = ("SE", "S", "SW", "W", "NW", "N", "NE", "E")


def clamp_u8(v: float) -> int:
    if v <= 0.0:
        return 0
    if v >= 255.0:
        return 255
    return int(v + 0.5)


class ImageRGBA:
    __slots__ = ("w", "h", "data")

    def __init__(self, w: int, h: int, data: bytearray | None = None) -> None:
        self.w = w
        self.h = h
        self.data = data if data is not None else bytearray(w * h * 4)

    def copy(self) -> "ImageRGBA":
        return ImageRGBA(self.w, self.h, bytearray(self.data))

    def flip_h(self) -> "ImageRGBA":
        out = ImageRGBA(self.w, self.h)
        w, h = self.w, self.h
        sd, dd = self.data, out.data
        for y in range(h):
            row = y * w * 4
            for x in range(w):
                si = row + x * 4
                di = row + (w - 1 - x) * 4
                dd[di:di + 4] = sd[si:si + 4]
        return out

    def get(self, x: int, y: int) -> tuple[int, int, int, int]:
        i = (y * self.w + x) * 4
        d = self.data
        return d[i], d[i + 1], d[i + 2], d[i + 3]

    def set(self, x: int, y: int, r: int, g: int, b: int, a: int) -> None:
        i = (y * self.w + x) * 4
        d = self.data
        d[i] = r
        d[i + 1] = g
        d[i + 2] = b
        d[i + 3] = a

    def blit_alpha(self, src: "ImageRGBA", dst_x: int, dst_y: int) -> None:
        sw, sh = src.w, src.h
        dw, dh = self.w, self.h
        sd, dd = src.data, self.data
        x0 = max(0, -dst_x)
        y0 = max(0, -dst_y)
        x1 = min(sw, dw - dst_x)
        y1 = min(sh, dh - dst_y)
        for sy in range(y0, y1):
            dy = dst_y + sy
            si = (sy * sw + x0) * 4
            di = (dy * dw + dst_x + x0) * 4
            for _ in range(x0, x1):
                sa = sd[si + 3]
                if sa == 255:
                    dd[di] = sd[si]
                    dd[di + 1] = sd[si + 1]
                    dd[di + 2] = sd[si + 2]
                    dd[di + 3] = 255
                elif sa > 0:
                    da = dd[di + 3]
                    fa = sa / 255.0
                    inv = 1.0 - fa
                    out_a = fa + (da / 255.0) * inv
                    if out_a > 0.001:
                        dd[di] = clamp_u8((sd[si] * fa + dd[di] * (da / 255.0) * inv) / out_a)
                        dd[di + 1] = clamp_u8((sd[si + 1] * fa + dd[di + 1] * (da / 255.0) * inv) / out_a)
                        dd[di + 2] = clamp_u8((sd[si + 2] * fa + dd[di + 2] * (da / 255.0) * inv) / out_a)
                        dd[di + 3] = clamp_u8(out_a * 255.0)
                si += 4
                di += 4

    def blit_replace(self, src: "ImageRGBA", dst_x: int, dst_y: int) -> None:
        sw, sh = src.w, src.h
        dw, dh = self.w, self.h
        row_bytes = sw * 4
        for sy in range(sh):
            dy = dst_y + sy
            if 0 <= dy < dh and 0 <= dst_x and dst_x + sw <= dw:
                si = sy * row_bytes
                di = (dy * dw + dst_x) * 4
                self.data[di:di + row_bytes] = src.data[si:si + row_bytes]

    def crop(self, x: int, y: int, cw: int, ch: int) -> "ImageRGBA":
        out = ImageRGBA(cw, ch)
        for ry in range(ch):
            sy = y + ry
            if 0 <= sy < self.h:
                si = (sy * self.w + x) * 4
                di = ry * cw * 4
                out.data[di:di + cw * 4] = self.data[si:si + cw * 4]
        return out

    def resize_bilinear(self, nw: int, nh: int) -> "ImageRGBA":
        out = ImageRGBA(nw, nh)
        sw, sh = self.w, self.h
        sd, dd = self.data, out.data
        sx_scale = sw / nw
        sy_scale = sh / nh
        if sx_scale > 1.45 and sy_scale > 1.45:
            for y in range(nh):
                y0 = int(y * sy_scale)
                y1 = min(sh, max(y0 + 1, int((y + 1) * sy_scale)))
                for x in range(nw):
                    x0 = int(x * sx_scale)
                    x1 = min(sw, max(x0 + 1, int((x + 1) * sx_scale)))
                    ar = ag = ab = aa = 0.0
                    cnt = 0.0
                    for sy in range(y0, y1):
                        row = sy * sw * 4
                        for sx in range(x0, x1):
                            idx = row + sx * 4
                            a = sd[idx + 3] / 255.0
                            ar += sd[idx] * a
                            ag += sd[idx + 1] * a
                            ab += sd[idx + 2] * a
                            aa += a
                            cnt += 1.0
                    oi = (y * nw + x) * 4
                    if aa > 0.001:
                        dd[oi] = clamp_u8(ar / aa)
                        dd[oi + 1] = clamp_u8(ag / aa)
                        dd[oi + 2] = clamp_u8(ab / aa)
                        dd[oi + 3] = clamp_u8((aa / cnt) * 255.0)
            return out

        for y in range(nh):
            fy = (y + 0.5) * sy_scale - 0.5
            y0 = max(0, min(sh - 1, int(math.floor(fy))))
            y1 = min(sh - 1, y0 + 1)
            wy = fy - y0
            for x in range(nw):
                fx = (x + 0.5) * sx_scale - 0.5
                x0 = max(0, min(sw - 1, int(math.floor(fx))))
                x1 = min(sw - 1, x0 + 1)
                wx = fx - x0
                i00 = (y0 * sw + x0) * 4
                i10 = (y0 * sw + x1) * 4
                i01 = (y1 * sw + x0) * 4
                i11 = (y1 * sw + x1) * 4
                oi = (y * nw + x) * 4
                for c in range(4):
                    top = sd[i00 + c] * (1.0 - wx) + sd[i10 + c] * wx
                    bot = sd[i01 + c] * (1.0 - wx) + sd[i11 + c] * wx
                    dd[oi + c] = clamp_u8(top * (1.0 - wy) + bot * wy)
        return out

    def save_png(self, path: Path) -> None:
        path.parent.mkdir(parents=True, exist_ok=True)
        stride = self.w * 4
        raw = bytearray(self.h * (stride + 1))
        for y in range(self.h):
            raw_off = y * (stride + 1)
            raw[raw_off] = 0
            src_off = y * stride
            raw[raw_off + 1:raw_off + 1 + stride] = self.data[src_off:src_off + stride]
        compressed = zlib.compress(bytes(raw), level=6)

        def chunk(tag: bytes, payload: bytes) -> bytes:
            crc = zlib.crc32(tag + payload) & 0xFFFFFFFF
            return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)

        ihdr = struct.pack(">IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0)
        png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", compressed) + chunk(b"IEND", b"")
        path.write_bytes(png)


def load_image_rgba(path: Path, target_w: int | None = None, target_h: int | None = None) -> ImageRGBA:
    ident = subprocess.check_output(
        ["identify", "-format", "%w %h", str(path)], text=True
    ).strip().split()
    w, h = int(ident[0]), int(ident[1])
    if target_w and target_h:
        w, h = target_w, target_h
        cmd = ["convert", str(path), "-resize", f"{w}x{h}!", "-alpha", "on", "-depth", "8", "rgba:-"]
    elif target_w and (w > target_w or h > target_w):
        scale = target_w / max(w, h)
        w = max(1, int(round(w * scale)))
        h = max(1, int(round(h * scale)))
        cmd = ["convert", str(path), "-resize", f"{w}x{h}!", "-alpha", "on", "-depth", "8", "rgba:-"]
    else:
        cmd = ["convert", str(path), "-alpha", "on", "-depth", "8", "rgba:-"]
    raw = subprocess.check_output(cmd)
    return ImageRGBA(w, h, bytearray(raw))


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(65536), b""):
            h.update(block)
    return h.hexdigest()


# ---------------------------------------------------------------------------
# Chroma-Key Cutout & Shadow Neutralization
# ---------------------------------------------------------------------------

def _is_magenta_bg(r: int, g: int, b: int) -> bool:
    return r > 145 and b > 135 and g < 120 and (r - g) > 60 and (b - g) > 55


def _is_magenta_shadow(r: int, g: int, b: int) -> bool:
    return r > 42 and b > 42 and g < 52 and (r - g) > 22 and (b - g) > 22


def key_magenta_sprite(img: ImageRGBA, keep_shadow: bool = True) -> ImageRGBA:
    w, h = img.w, img.h
    out = img.copy()
    d = out.data
    visited = bytearray(w * h)
    q: collections.deque[tuple[int, int]] = collections.deque()

    for x in range(w):
        for y in (0, h - 1):
            idx = y * w + x
            if not visited[idx]:
                visited[idx] = 1
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            idx = y * w + x
            if not visited[idx]:
                visited[idx] = 1
                q.append((x, y))

    while q:
        x, y = q.popleft()
        pi = (y * w + x) * 4
        r, g, b = d[pi], d[pi + 1], d[pi + 2]
        if _is_magenta_bg(r, g, b):
            d[pi] = d[pi + 1] = d[pi + 2] = d[pi + 3] = 0
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h:
                    ni = ny * w + nx
                    if not visited[ni]:
                        visited[ni] = 1
                        q.append((nx, ny))
        elif _is_magenta_shadow(r, g, b):
            if keep_shadow:
                lum = (r + b) * 0.5
                alpha = clamp_u8(148.0 - lum * 0.42)
                d[pi] = 8
                d[pi + 1] = 10
                d[pi + 2] = 14
                d[pi + 3] = max(62, min(140, alpha))
            else:
                d[pi + 3] = 0
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h:
                    ni = ny * w + nx
                    if not visited[ni]:
                        visited[ni] = 1
                        q.append((nx, ny))

    # Interior tiny magenta holes (lattice towers, wheel gaps)
    for i in range(0, w * h * 4, 4):
        if d[i + 3] == 255 and _is_magenta_bg(d[i], d[i + 1], d[i + 2]):
            d[i] = d[i + 1] = d[i + 2] = d[i + 3] = 0

    # Despill outer fringe pixels so zero magenta halo remains over grass
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            pi = (y * w + x) * 4
            if d[pi + 3] == 0:
                continue
            if (
                d[pi - 1] == 0 or d[pi + 7] == 0
                or d[((y - 1) * w + x) * 4 + 3] == 0
                or d[((y + 1) * w + x) * 4 + 3] == 0
            ):
                r, g, b = d[pi], d[pi + 1], d[pi + 2]
                if r > g + 28 and b > g + 24:
                    d[pi] = clamp_u8(min(r, g + 14))
                    d[pi + 2] = clamp_u8(min(b, g + 16))
                    d[pi + 3] = min(d[pi + 3], 140)
    return out


def trim_alpha_bbox(img: ImageRGBA, alpha_thresh: int = 160) -> tuple[int, int, int, int]:
    w, h = img.w, img.h
    d = img.data
    min_x, min_y = w, h
    max_x, max_y = 0, 0
    found = False
    for y in range(h):
        row = y * w * 4
        for x in range(w):
            if d[row + x * 4 + 3] > alpha_thresh:
                found = True
                if x < min_x:
                    min_x = x
                if x > max_x:
                    max_x = x
                if y < min_y:
                    min_y = y
                if y > max_y:
                    max_y = y
    if not found:
        return 0, 0, w, h
    return min_x, min_y, max_x - min_x + 1, max_y - min_y + 1


def fit_sprite_to_slot(
    img: ImageRGBA,
    slot_w: int,
    slot_h: int,
    pad: int = 8,
    anchor_mode: str = "bottom",
    scale_override: float | None = None,
) -> ImageRGBA:
    # Trim using opaque body pixels so shadows stay aligned relative to hull/feet
    bx, by, bw, bh = trim_alpha_bbox(img, alpha_thresh=170)
    # Include soft shadow margin slightly around body
    pad_src = 18
    sx0 = max(0, bx - pad_src)
    sy0 = max(0, by - 4)
    sx1 = min(img.w, bx + bw + pad_src)
    sy1 = min(img.h, by + bh + pad_src)
    cropped = img.crop(sx0, sy0, sx1 - sx0, sy1 - sy0)
    cw, ch = cropped.w, cropped.h
    avail_w = slot_w - pad * 2
    avail_h = slot_h - pad * 2
    scale = scale_override if scale_override else min(avail_w / cw, avail_h / ch)
    tw = max(1, int(round(cw * scale)))
    th = max(1, int(round(ch * scale)))
    resized = cropped.resize_bilinear(tw, th)
    slot = ImageRGBA(slot_w, slot_h)
    dx = (slot_w - tw) // 2
    if anchor_mode == "center":
        dy = (slot_h - th) // 2
    else:
        dy = slot_h - pad - th
    slot.blit_alpha(resized, dx, dy)
    return slot


# ---------------------------------------------------------------------------
# 1. Terrain Atlas (512x256 RGBA — Seamless Classic RA2 Meadow Tiles)
# ---------------------------------------------------------------------------

def _sample_wrap(tex: ImageRGBA, u: float, v: float) -> tuple[int, int, int]:
    tx = int(math.floor(u)) % tex.w
    ty = int(math.floor(v)) % tex.h
    i = (ty * tex.w + tx) * 4
    return tex.data[i], tex.data[i + 1], tex.data[i + 2]


def _make_diamond_tile(
    tex: ImageRGBA,
    tw: int,
    th: int,
    u_off: float,
    v_off: float,
    uv_scale: float,
    tint: tuple[float, float, float] = (1.0, 1.0, 1.0),
    bevel: float = 0.0,
) -> ImageRGBA:
    tile = ImageRGBA(tw, th)
    hw = tw * 0.5
    hh = th * 0.5
    for y in range(th):
        dy = (y + 0.5 - hh) / hh
        for x in range(tw):
            dx = (x + 0.5 - hw) / hw
            dist = abs(dx) + abs(dy)
            if dist > 1.045:
                continue
            wu = (dx + dy) * uv_scale + u_off
            wv = (dy - dx) * uv_scale + v_off
            r, g, b = _sample_wrap(tex, wu, wv)
            edge_shade = 1.0 - max(0.0, dist - 0.88) * bevel * 2.0
            nw_bias = 1.0 + (-dx * 0.008 - dy * 0.012)
            mult = edge_shade * nw_bias
            tile.set(
                x, y,
                clamp_u8(r * tint[0] * mult),
                clamp_u8(g * tint[1] * mult),
                clamp_u8(b * tint[2] * mult),
                255,
            )
    return tile


def _make_road_tile(grass: ImageRGBA, road: ImageRGBA, tw: int, th: int, mode: str) -> ImageRGBA:
    tile = _make_diamond_tile(grass, tw, th, 40.0, 20.0, 112.0, (0.99, 1.0, 0.97), 0.0)
    hw, hh = tw * 0.5, th * 0.5
    for y in range(th):
        dy = (y + 0.5 - hh) / hh
        for x in range(tw):
            dx = (x + 0.5 - hw) / hw
            if abs(dx) + abs(dy) > 1.045:
                continue
            lx = dx + dy  # +1 on SE edge (x+1), -1 on NW edge (x-1)
            ly = dy - dx  # +1 on SW edge (y+1), -1 on NE edge (y-1)
            on_road = False
            shoulder = False
            center_line = False
            if mode == "ne_sw":
                on_road = abs(ly) < 0.64
                shoulder = 0.53 <= abs(ly) < 0.72
                center_line = abs(ly) < 0.042 and abs(lx) < 0.44
            elif mode == "nw_se":
                on_road = abs(lx) < 0.64
                shoulder = 0.53 <= abs(lx) < 0.72
                center_line = abs(lx) < 0.042 and abs(ly) < 0.44
            elif mode == "cross":
                on_road = abs(lx) < 0.64 or abs(ly) < 0.64
                shoulder = abs(lx) >= 0.53 and abs(ly) >= 0.53 and on_road
            elif mode == "curve_ne_se":
                # Connects NE (ly < 0) and SE (lx > 0)
                on_road = (abs(lx) < 0.64 and ly < 0.64) or (abs(ly) < 0.64 and lx > -0.64)
                shoulder = on_road and (lx <= -0.53 or ly >= 0.53)
                d_arc = math.sqrt((lx - 1.0) ** 2 + (ly + 1.0) ** 2)
                center_line = abs(d_arc - 1.0) < 0.045
            elif mode == "curve_se_sw":
                on_road = (abs(ly) < 0.64 and lx > -0.64) or (abs(lx) < 0.64 and ly > -0.64)
                shoulder = on_road and (lx <= -0.53 or ly <= -0.53)
                d_arc = math.sqrt((lx - 1.0) ** 2 + (ly - 1.0) ** 2)
                center_line = abs(d_arc - 1.0) < 0.045
            elif mode == "curve_sw_nw":
                on_road = (abs(lx) < 0.64 and ly > -0.64) or (abs(ly) < 0.64 and lx < 0.64)
                shoulder = on_road and (lx >= 0.53 or ly <= -0.53)
                d_arc = math.sqrt((lx + 1.0) ** 2 + (ly - 1.0) ** 2)
                center_line = abs(d_arc - 1.0) < 0.045
            elif mode == "curve_nw_ne":
                on_road = (abs(ly) < 0.64 and lx < 0.64) or (abs(lx) < 0.64 and ly < 0.64)
                shoulder = on_road and (lx >= 0.53 or ly >= 0.53)
                d_arc = math.sqrt((lx + 1.0) ** 2 + (ly + 1.0) ** 2)
                center_line = abs(d_arc - 1.0) < 0.045

            if on_road:
                rr, rg, rb = _sample_wrap(road, lx * 110.0 + 128.0, ly * 110.0 + 128.0)
                if center_line:
                    rr = clamp_u8(rr * 0.35 + 214 * 0.65)
                    rg = clamp_u8(rg * 0.35 + 198 * 0.65)
                    rb = clamp_u8(rb * 0.35 + 122 * 0.65)
                elif shoulder:
                    rr = clamp_u8(rr * 0.62 + 136 * 0.38)
                    rg = clamp_u8(rg * 0.62 + 122 * 0.38)
                    rb = clamp_u8(rb * 0.62 + 90 * 0.38)
                tile.set(x, y, rr, rg, rb, 255)
    return tile


def _make_shore_overlay(dirt: ImageRGBA, tw: int, th: int, edge: str) -> ImageRGBA:
    tile = ImageRGBA(tw, th)
    hw, hh = tw * 0.5, th * 0.5
    for y in range(th):
        dy = (y + 0.5 - hh) / hh
        for x in range(tw):
            dx = (x + 0.5 - hw) / hw
            if abs(dx) + abs(dy) > 1.045:
                continue
            lx = dx + dy  # -1 NW, +1 SE
            ly = dy - dx  # -1 NE, +1 SW
            if edge == "ne":
                d = ly + 1.0
                wave = math.sin(lx * 7.2 + 0.4) * 0.06
            elif edge == "se":
                d = 1.0 - lx
                wave = math.sin(ly * 7.0 + 1.1) * 0.06
            elif edge == "sw":
                d = 1.0 - ly
                wave = math.sin(lx * 7.4 + 2.0) * 0.06
            else:  # nw
                d = lx + 1.0
                wave = math.sin(ly * 7.1 + 2.8) * 0.06
            nd = d + wave
            if nd < 0.24:
                dr, dg, db = _sample_wrap(dirt, lx * 92.0 + 64.0, ly * 92.0 + 64.0)
                fade = clamp_u8((1.0 - max(0.0, nd - 0.14) / 0.10) * 245.0)
                tile.set(x, y, clamp_u8(dr * 1.05), clamp_u8(dg * 0.99), clamp_u8(db * 0.84), fade)
            elif nd < 0.34:
                foam_t = 1.0 - (nd - 0.24) / 0.10
                tile.set(x, y, 210, 232, 238, clamp_u8(foam_t * 165.0))
    return tile


def _make_bridge_tile(water: ImageRGBA, bridge: ImageRGBA, tw: int, th: int, axis: str) -> ImageRGBA:
    tile = _make_diamond_tile(water, tw, th, 20.0, 20.0, 96.0, (0.86, 0.92, 0.98), 0.0)
    hw, hh = tw * 0.5, th * 0.5
    for y in range(th):
        dy = (y + 0.5 - hh) / hh
        for x in range(tw):
            dx = (x + 0.5 - hw) / hw
            if abs(dx) + abs(dy) > 1.045:
                continue
            lx = dx + dy
            ly = dy - dx
            cross_v = abs(ly) if axis == "x" else abs(lx)
            along_v = lx if axis == "x" else ly
            if cross_v < 0.78:
                br, bg, bb = _sample_wrap(bridge, lx * 118.0 + 32.0, ly * 118.0 + 24.0)
                if cross_v >= 0.65:
                    # Raised steel/concrete guardrail curb
                    br = clamp_u8(br * 0.72 + 128 * 0.28)
                    bg = clamp_u8(bg * 0.72 + 132 * 0.28)
                    bb = clamp_u8(bb * 0.72 + 138 * 0.28)
                elif abs(along_v * 3.0 - round(along_v * 3.0)) < 0.06:
                    br = clamp_u8(br * 0.80)
                    bg = clamp_u8(bg * 0.80)
                    bb = clamp_u8(bb * 0.80)
                tile.set(x, y, br, bg, bb, 255)
    return tile


def _make_ramp_tile(dirt: ImageRGBA, cliff: ImageRGBA, tw: int, th: int, axis: str) -> ImageRGBA:
    tile = _make_diamond_tile(dirt, tw, th, 50.0, 42.0, 102.0, (0.96, 0.93, 0.84), 0.02)
    hw, hh = tw * 0.5, th * 0.5
    for y in range(th):
        dy = (y + 0.5 - hh) / hh
        for x in range(tw):
            dx = (x + 0.5 - hw) / hw
            if abs(dx) + abs(dy) > 1.045:
                continue
            lx = dx + dy
            ly = dy - dx
            along = lx if axis == "x" else ly
            across = abs(ly) if axis == "x" else abs(lx)
            cr, cg, cb = _sample_wrap(cliff, lx * 96.0 + 16.0, ly * 96.0 + 48.0)
            if across < 0.68:
                # Graded light earth/concrete ramp surface with clear tread ribs
                stripe = 0.88 if (int((along + 2.0) * 6.0) % 2 == 0) else 1.06
                shade = (0.94 + along * 0.14) * stripe
                tile.set(
                    x, y,
                    clamp_u8((cr * 0.55 + 178 * 0.45) * shade),
                    clamp_u8((cg * 0.55 + 158 * 0.45) * shade),
                    clamp_u8((cb * 0.55 + 124 * 0.45) * shade),
                    255,
                )
            else:
                tile.set(x, y, clamp_u8(cr * 0.78), clamp_u8(cg * 0.74), clamp_u8(cb * 0.68), 255)
    return tile


def _make_overlay_diamond(tw: int, th: int, fill_rgba: tuple[int, int, int, int], border_rgba: tuple[int, int, int, int], thickness: float = 0.08) -> ImageRGBA:
    tile = ImageRGBA(tw, th)
    hw, hh = tw * 0.5, th * 0.5
    for y in range(th):
        dy = (y + 0.5 - hh) / hh
        for x in range(tw):
            dx = (x + 0.5 - hw) / hw
            dist = abs(dx) + abs(dy)
            if dist > 1.0:
                continue
            if dist >= 1.0 - thickness:
                tile.set(x, y, *border_rgba)
            elif fill_rgba[3] > 0:
                tile.set(x, y, *fill_rgba)
    return tile


def build_terrain_atlas() -> dict:
    grass = load_image_rgba(SRC_DIR / "terrain_grass.jpg", 256)
    dirt = load_image_rgba(SRC_DIR / "terrain_dirt.jpg", 256)
    road = load_image_rgba(SRC_DIR / "terrain_road.jpg", 256)
    water = load_image_rgba(SRC_DIR / "terrain_water.jpg", 256)
    bridge = load_image_rgba(SRC_DIR / "terrain_bridge.jpg", 256)
    cliff = load_image_rgba(SRC_DIR / "terrain_cliff.jpg", 256)

    atlas = ImageRGBA(512, 512)
    tw, th = 128, 64

    tiles = {
        # Row 0: Seamless meadow variants + dirt edge
        "grass_a": (0, 0, _make_diamond_tile(grass, tw, th, 0.0, 0.0, 112.0, (1.01, 1.02, 0.96), 0.0)),
        "grass_b": (1, 0, _make_diamond_tile(grass, tw, th, 72.0, 64.0, 112.0, (0.985, 1.00, 0.95), 0.0)),
        "grass_wild": (2, 0, _make_diamond_tile(grass, tw, th, 136.0, 32.0, 112.0, (0.965, 0.99, 0.91), 0.0)),
        "dirt_edge": (3, 0, _make_diamond_tile(dirt, tw, th, 16.0, 24.0, 96.0, (0.98, 0.95, 0.88), 0.0)),
        # Row 1: Roads + ore bed
        "road_ne_sw": (0, 1, _make_road_tile(grass, road, tw, th, "ne_sw")),
        "road_nw_se": (1, 1, _make_road_tile(grass, road, tw, th, "nw_se")),
        "road_cross": (2, 1, _make_road_tile(grass, road, tw, th, "cross")),
        "ore_ground": (3, 1, _make_diamond_tile(dirt, tw, th, 92.0, 88.0, 104.0, (0.78, 0.72, 0.56), 0.02)),
        # Row 2: Water animation + legacy bridge + cliff top
        "water_a": (0, 2, _make_diamond_tile(water, tw, th, 0.0, 0.0, 96.0, (0.97, 1.01, 1.04), 0.0)),
        "water_b": (1, 2, _make_diamond_tile(water, tw, th, 80.0, 56.0, 96.0, (1.03, 1.05, 1.07), 0.0)),
        "bridge_deck": (2, 2, _make_bridge_tile(water, bridge, tw, th, "x")),
        "cliff_rock": (3, 2, _make_diamond_tile(cliff, tw, th, 20.0, 32.0, 96.0, (1.02, 0.98, 0.93), 0.06)),
        # Row 4: Directional shoreline edge overlays (water bank sand + foam)
        "shore_ne": (0, 4, _make_shore_overlay(dirt, tw, th, "ne")),
        "shore_se": (1, 4, _make_shore_overlay(dirt, tw, th, "se")),
        "shore_sw": (2, 4, _make_shore_overlay(dirt, tw, th, "sw")),
        "shore_nw": (3, 4, _make_shore_overlay(dirt, tw, th, "nw")),
        # Row 5: Road corner auto-tiles
        "road_curve_ne_se": (0, 5, _make_road_tile(grass, road, tw, th, "curve_ne_se")),
        "road_curve_se_sw": (1, 5, _make_road_tile(grass, road, tw, th, "curve_se_sw")),
        "road_curve_sw_nw": (2, 5, _make_road_tile(grass, road, tw, th, "curve_sw_nw")),
        "road_curve_nw_ne": (3, 5, _make_road_tile(grass, road, tw, th, "curve_nw_ne")),
        # Row 6: Directional bridges with guardrails + extra dirt variation
        "bridge_nw_se": (0, 6, _make_bridge_tile(water, bridge, tw, th, "x")),
        "bridge_ne_sw": (1, 6, _make_bridge_tile(water, bridge, tw, th, "y")),
        "dirt_patch_a": (2, 6, _make_diamond_tile(dirt, tw, th, 112.0, 14.0, 96.0, (0.94, 0.90, 0.80), 0.0)),
        "dirt_patch_b": (3, 6, _make_diamond_tile(dirt, tw, th, 28.0, 140.0, 100.0, (0.88, 0.84, 0.74), 0.0)),
        # Row 7: Walkable elevation ramps + dimetric grid/buildability overlays
        "ramp_nw_se": (0, 7, _make_ramp_tile(dirt, cliff, tw, th, "x")),
        "ramp_ne_sw": (1, 7, _make_ramp_tile(dirt, cliff, tw, th, "y")),
        "build_grid_ok": (2, 7, _make_overlay_diamond(tw, th, (42, 210, 112, 46), (72, 240, 142, 165), 0.06)),
        "build_grid_bad": (3, 7, _make_overlay_diamond(tw, th, (225, 58, 52, 56), (255, 92, 84, 175), 0.06)),
    }

    rects: dict[str, list[int]] = {}
    for name, (cx, cy, tile_img) in tiles.items():
        px, py = cx * tw, cy * th
        atlas.blit_replace(tile_img, px, py)
        rects[name] = [px, py, tw, th]

    # Row 3: Cliff faces + crater decal + crisp selection ring
    cliff_l = cliff.resize_bilinear(128, 64)
    cliff_r = cliff.resize_bilinear(128, 64)
    for i in range(0, len(cliff_l.data), 4):
        cliff_l.data[i] = clamp_u8(cliff_l.data[i] * 0.86)
        cliff_l.data[i + 1] = clamp_u8(cliff_l.data[i + 1] * 0.83)
        cliff_l.data[i + 2] = clamp_u8(cliff_l.data[i + 2] * 0.78)
        cliff_r.data[i] = clamp_u8(cliff_r.data[i] * 0.56)
        cliff_r.data[i + 1] = clamp_u8(cliff_r.data[i + 1] * 0.54)
        cliff_r.data[i + 2] = clamp_u8(cliff_r.data[i + 2] * 0.50)
    atlas.blit_replace(cliff_l, 0, 192)
    atlas.blit_replace(cliff_r, 128, 192)
    rects["cliff_wall_l"] = [0, 192, 128, 64]
    rects["cliff_wall_r"] = [128, 192, 128, 64]

    crater = ImageRGBA(128, 64)
    for y in range(64):
        dy = (y - 32.0) / 26.0
        for x in range(128):
            dx = (x - 64.0) / 52.0
            r = math.sqrt(dx * dx + dy * dy)
            rn = r + (math.sin(x * 0.31) * math.cos(y * 0.43)) * 0.07
            if rn < 1.0:
                a = clamp_u8((1.0 - rn * rn) * 195.0)
                if rn < 0.48:
                    crater.set(x, y, 18, 15, 13, a)
                elif rn < 0.72:
                    crater.set(x, y, 42, 34, 27, a)
                else:
                    crater.set(x, y, 68, 56, 42, clamp_u8(a * 0.65))
    atlas.blit_replace(crater, 256, 192)
    rects["crater_decal"] = [256, 192, 128, 64]

    sel_ring = ImageRGBA(128, 64)
    for y in range(64):
        dy = (y - 32.0) / 25.0
        for x in range(128):
            dx = (x - 64.0) / 50.0
            r = math.sqrt(dx * dx + dy * dy)
            if 0.87 <= r <= 1.0:
                sel_ring.set(x, y, 80, 248, 215, 228)
    atlas.blit_replace(sel_ring, 384, 192)
    rects["selection_ring"] = [384, 192, 128, 64]

    atlas.save_png(OUT_DIR / "terrain_atlas.png")
    return {
        "file": "res://assets/sprites/terrain_atlas.png",
        "size": [512, 512],
        "tile_size": [128, 64],
        "tiles": rects,
    }


# ---------------------------------------------------------------------------
# 2. Ore Patch Atlas (512x128 RGBA)
# ---------------------------------------------------------------------------

def build_ore_atlas() -> dict:
    raw = load_image_rgba(SRC_DIR / "ore_patch.jpg", 320)
    keyed = key_magenta_sprite(raw, keep_shadow=True)
    bx, by, bw, bh = trim_alpha_bbox(keyed, alpha_thresh=100)
    cropped = keyed.crop(bx, by, bw, bh)

    atlas = ImageRGBA(512, 128)
    rects = {}
    for name, idx, sc, bright in (
        ("ore_high", 0, 1.00, 1.00),
        ("ore_med", 1, 0.78, 0.92),
        ("ore_low", 2, 0.56, 0.82),
        ("ore_rich", 3, 1.04, 1.12),
    ):
        sw, sh = int(116 * sc), int(104 * sc)
        sp = cropped.resize_bilinear(sw, sh)
        if bright != 1.0:
            d = sp.data
            for i in range(0, len(d), 4):
                if d[i + 3] > 0:
                    d[i] = clamp_u8(d[i] * bright)
                    d[i + 1] = clamp_u8(d[i + 1] * bright)
                    d[i + 2] = clamp_u8(d[i + 2] * 0.96)
        dx = idx * 128 + (128 - sw) // 2
        dy = 128 - 10 - sh
        atlas.blit_alpha(sp, dx, dy)
        rects[name] = [idx * 128, 0, 128, 128]

    atlas.save_png(OUT_DIR / "ore_atlas.png")
    return {"file": "res://assets/sprites/ore_atlas.png", "size": [512, 128], "frame_size": [128, 128], "frames": rects}


# ---------------------------------------------------------------------------
# 3. Buildings Atlas (1024x1024 RGBA)
# ---------------------------------------------------------------------------

def key_white_sprite(src: ImageRGBA) -> ImageRGBA:
    w, h = src.w, src.h
    out = ImageRGBA(w, h, bytearray(src.data))
    d = out.data
    visited = bytearray(w * h)
    q: collections.deque[tuple[int, int]] = collections.deque()

    def _is_white_bg(idx: int) -> bool:
        r, g, b = d[idx], d[idx + 1], d[idx + 2]
        return r >= 228 and g >= 228 and b >= 228 and max(r, g, b) - min(r, g, b) <= 22

    for x in range(w):
        for y in (0, h - 1):
            p = y * w + x
            if not visited[p] and _is_white_bg(p * 4):
                visited[p] = 1
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            p = y * w + x
            if not visited[p] and _is_white_bg(p * 4):
                visited[p] = 1
                q.append((x, y))

    while q:
        x, y = q.popleft()
        di = (y * w + x) * 4
        d[di + 3] = 0
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                np = ny * w + nx
                if not visited[np] and _is_white_bg(np * 4):
                    visited[np] = 1
                    q.append((nx, ny))

    # Feather single-pixel bright fringe bordering transparent cutout
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            pi = (y * w + x) * 4
            if d[pi + 3] == 0:
                continue
            r, g, b = d[pi], d[pi + 1], d[pi + 2]
            if r >= 200 and g >= 200 and b >= 200 and max(r, g, b) - min(r, g, b) <= 24:
                has_bg = (
                    d[((y - 1) * w + x) * 4 + 3] == 0
                    or d[((y + 1) * w + x) * 4 + 3] == 0
                    or d[(y * w + (x - 1)) * 4 + 3] == 0
                    or d[(y * w + (x + 1)) * 4 + 3] == 0
                )
                if has_bg:
                    lum = (r + g + b) / 3.0
                    d[pi + 3] = clamp_u8((240.0 - lum) / 40.0 * 210.0)
    return out


def build_buildings_atlas() -> dict:
    atlas = ImageRGBA(1024, 1024)
    specs = [
        ("hq_aegis", "aegis_command_hub.jpg", 0, 0, 448, 416, [0.5, 0.74], "magenta"),
        ("hq_pact", "iron_outpost_hq.jpg", 448, 0, 448, 416, [0.5, 0.74], "magenta"),
        ("barracks_aegis", "aegis_barracks.jpg", 0, 416, 320, 296, [0.5, 0.74], "magenta"),
        ("power_aegis", "aegis_power_core.jpg", 320, 416, 320, 296, [0.5, 0.74], "magenta"),
        ("barracks_pact", "iron_depot.jpg", 640, 416, 320, 296, [0.5, 0.74], "magenta"),
        ("refinery_aegis", "aegis_refinery.jpg", 0, 712, 320, 296, [0.5, 0.74], "white"),
        ("factory_aegis", "aegis_war_factory.jpg", 320, 712, 320, 296, [0.5, 0.74], "white"),
        ("turret_aegis", "aegis_defense_turret.jpg", 640, 712, 320, 296, [0.5, 0.74], "white"),
    ]
    entries = {}
    for style, fname, x, y, sw, sh, anchor, key_mode in specs:
        raw = load_image_rgba(SRC_DIR / fname, 560)
        keyed = key_white_sprite(raw) if key_mode == "white" else key_magenta_sprite(raw, keep_shadow=True)
        slot = fit_sprite_to_slot(keyed, sw, sh, pad=8, anchor_mode="bottom")
        atlas.blit_replace(slot, x, y)
        entries[style] = {"rect": [x, y, sw, sh], "anchor": anchor}
    atlas.save_png(OUT_DIR / "buildings_atlas.png")
    return {"file": "res://assets/sprites/buildings_atlas.png", "size": [1024, 1024], "buildings": entries}


def build_buildings_stage6_atlas() -> dict:
    atlas = ImageRGBA(1024, 512)
    specs = [
        ("radar_aegis", "aegis_radar_dome.jpg", 0, 0, 340, 384, [0.5, 0.78], "white"),
        ("spire_aegis", "aegis_arc_spire.jpg", 340, 0, 340, 384, [0.5, 0.80], "white"),
        ("turret_pact", "iron_bunker_turret.jpg", 680, 0, 340, 384, [0.5, 0.74], "white"),
    ]
    entries = {}
    for style, fname, x, y, sw, sh, anchor, key_mode in specs:
        raw = load_image_rgba(SRC_DIR / fname, 560)
        keyed = key_white_sprite(raw) if key_mode == "white" else key_magenta_sprite(raw, keep_shadow=True)
        slot = fit_sprite_to_slot(keyed, sw, sh, pad=10, anchor_mode="bottom")
        atlas.blit_replace(slot, x, y)
        entries[style] = {"rect": [x, y, sw, sh], "anchor": anchor}
    atlas.save_png(OUT_DIR / "buildings_stage6_atlas.png")
    return {
        "file": "res://assets/sprites/buildings_stage6_atlas.png",
        "size": [1024, 512],
        "buildings": entries,
    }


# ---------------------------------------------------------------------------
# 4. Explosion Atlas (512x512 RGBA, 2px edge-trimmed cells)
# ---------------------------------------------------------------------------

def build_explosion_atlas() -> dict:
    raw = load_image_rgba(SRC_DIR / "explosion_sheet.jpg", 512)
    cell = 128
    atlas = ImageRGBA(512, 512)

    for row in range(4):
        for col in range(4):
            cx, cy = col * cell, row * cell
            sub = raw.crop(cx, cy, cell, cell)
            corners = [sub.get(4, 4), sub.get(cell - 5, 4), sub.get(4, cell - 5), sub.get(cell - 5, cell - 5)]
            avg_lum = sum((c[0] + c[1] + c[2]) / 3.0 for c in corners) / 4.0
            d = sub.data

            # Clear outer 3px frame margin to prevent any residual white hairline seams
            for y in range(cell):
                for x in range(cell):
                    if x < 3 or x >= cell - 3 or y < 3 or y >= cell - 3:
                        d[(y * cell + x) * 4 + 3] = 0

            if avg_lum > 180.0:
                visited = bytearray(cell * cell)
                q: collections.deque[tuple[int, int]] = collections.deque()
                for sx in range(cell):
                    for sy in (3, cell - 4):
                        visited[sy * cell + sx] = 1
                        q.append((sx, sy))
                for sy in range(cell):
                    for sx in (3, cell - 4):
                        idx = sy * cell + sx
                        if not visited[idx]:
                            visited[idx] = 1
                            q.append((sx, sy))
                while q:
                    x, y = q.popleft()
                    pi = (y * cell + x) * 4
                    lum = (d[pi] + d[pi + 1] + d[pi + 2]) / 3.0
                    if lum > 220.0:
                        d[pi + 3] = 0
                        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                            if 3 <= nx < cell - 3 and 3 <= ny < cell - 3:
                                ni = ny * cell + nx
                                if not visited[ni]:
                                    visited[ni] = 1
                                    q.append((nx, ny))
                    elif lum > 180.0:
                        d[pi + 3] = clamp_u8((220.0 - lum) / 40.0 * 210.0)
                for i in range(0, len(d), 4):
                    if d[i + 3] > 0:
                        d[i] = clamp_u8(d[i] * 0.88)
                        d[i + 1] = clamp_u8(d[i + 1] * 0.88)
                        d[i + 2] = clamp_u8(d[i + 2] * 0.90)
            else:
                for i in range(0, len(d), 4):
                    mx = max(d[i], d[i + 1], d[i + 2])
                    if mx < 16:
                        d[i + 3] = 0
                    elif mx < 64:
                        d[i + 3] = clamp_u8((mx - 16) / 48.0 * 245.0)
                    else:
                        d[i + 3] = 255
            atlas.blit_replace(sub, cx, cy)

    atlas.save_png(OUT_DIR / "explosion_atlas.png")
    return {
        "file": "res://assets/sprites/explosion_atlas.png",
        "size": [512, 512],
        "frame_size": [128, 128],
        "cols": 4,
        "rows": 4,
        "frame_count": 16,
    }


# ---------------------------------------------------------------------------
# 5. Painted 8-Direction Vehicle Atlases (1024x512 RGBA, 256x256 HD Cells!)
# ---------------------------------------------------------------------------

def build_vehicle_8dir_atlas(src_name: str, out_name: str, target_body_px: int) -> dict:
    # Source 4x2 turntable layout (verified visually):
    #   (0,0)=S, (1,0)=SW, (2,0)=W, (3,0)=NW
    #   (0,1)=N, (1,1)=NE, (2,1)=E, (3,1)=SE
    src_to_dir8 = {
        "SE": (3, 1),
        "S":  (0, 0),
        "SW": (1, 0),
        "W":  (2, 0),
        "NW": (3, 0),
        "N":  (0, 1),
        "NE": (1, 1),
        "E":  (2, 1),
    }
    sheet = load_image_rgba(SRC_DIR / src_name, 1408, 768)
    cw, ch = sheet.w // 4, sheet.h // 2

    atlas = ImageRGBA(1024, 512)
    cell = 256
    for idx, dname in enumerate(DIR8_ORDER):
        sc, sr = src_to_dir8[dname]
        raw_cell = sheet.crop(sc * cw, sr * ch, cw, ch)
        # Clear tiny neighbor bleed along vertical cell borders
        for cy in range(raw_cell.h):
            for cx in range(10):
                raw_cell.set(cx, cy, 255, 0, 255, 255)
            for cx in range(raw_cell.w - 10, raw_cell.w):
                raw_cell.set(cx, cy, 255, 0, 255, 255)
        keyed = key_magenta_sprite(raw_cell, keep_shadow=True)
        # Scale proportionally to consistent body span across all 8 angles
        bx, by, bw, bh = trim_alpha_bbox(keyed, alpha_thresh=180)
        span = max(bw, bh)
        scale = min((target_body_px) / max(1, span), (cell - 20) / max(1, bh + 20))
        slot = fit_sprite_to_slot(keyed, cell, cell, pad=12, anchor_mode="center", scale_override=scale)
        dx = (idx % 4) * cell
        dy = (idx // 4) * cell
        atlas.blit_replace(slot, dx, dy)

    atlas.save_png(OUT_DIR / out_name)
    return {
        "file": f"res://assets/sprites/{out_name}",
        "size": [1024, 512],
        "frame_size": [256, 256],
        "directions": 8,
        "dir_order": list(DIR8_ORDER),
        "cols": 4,
        "rows": 2,
        "anchor": [0.5, 0.56],
    }


# ---------------------------------------------------------------------------
# 6. Painted 8-Direction Infantry Atlas (1024x512 RGBA, 128x128 HD Cells!)
# ---------------------------------------------------------------------------

def _add_muzzle_flash(sprite: ImageRGBA, dir_name: str, color: tuple[int, int, int]) -> ImageRGBA:
    out = sprite.copy()
    # Slight muzzle burst offset aligned to rifle facing
    offsets = {
        "SE": (92, 62),
        "S":  (80, 68),
        "SW": (36, 62),
        "W":  (28, 54),
        "NW": (32, 46),
        "N":  (28, 44),
        "NE": (92, 46),
        "E":  (98, 54),
    }
    fx, fy = offsets.get(dir_name, (86, 56))
    for y in range(max(0, fy - 12), min(out.h, fy + 13)):
        for x in range(max(0, fx - 12), min(out.w, fx + 13)):
            dx, dy = x - fx, y - fy
            d = math.sqrt(dx * dx + dy * dy)
            if d < 11.0:
                if d < 4.5:
                    out.set(x, y, 255, 255, 240, 250)
                else:
                    a = clamp_u8((1.0 - d / 11.0) * 230.0)
                    out.set(x, y, color[0], color[1], color[2], a)
    return out


def build_infantry_atlas() -> dict:
    # 1024x512 RGBA = 8 cols (directions SE,S,SW,W,NW,N,NE,E) x 4 rows (128x128 cells):
    #   Row 0: aegis_striker idle/move
    #   Row 1: aegis_striker fire (with cyan pulse flash!)
    #   Row 2: iron_conscript idle/move
    #   Row 3: iron_conscript fire (with warm amber flash!)
    atlas = ImageRGBA(1024, 512)
    cell = 128

    # Striker clean visual cells: (2,0)=front-right, (3,0)=front-left, (1,1)=back-left
    striker_sheet = load_image_rgba(SRC_DIR / "striker_8dir.jpg", 1408, 768)
    scw, sch = striker_sheet.w // 4, striker_sheet.h // 2
    s_fr = key_magenta_sprite(striker_sheet.crop(2 * scw, 0, scw, sch), keep_shadow=True)
    s_fl = key_magenta_sprite(striker_sheet.crop(3 * scw, 0, scw, sch), keep_shadow=True)
    s_bl = key_magenta_sprite(striker_sheet.crop(1 * scw, sch, scw, sch), keep_shadow=True)
    s_br = s_bl.flip_h()
    s_e = key_magenta_sprite(striker_sheet.crop(1 * scw, 0, scw, sch), keep_shadow=True)
    s_w = s_e.flip_h()
    striker_dirs = {
        "SE": s_fr, "S": s_fr, "SW": s_fl, "W": s_w,
        "NW": s_bl, "N": s_bl, "NE": s_br, "E": s_e,
    }

    # Pact Trooper clean visual cells: (1,0)=SE, (2,1)=S, (2,0)=N, (3,0)=NW, (0,1)=E
    pact_sheet = load_image_rgba(SRC_DIR / "conscript_8dir.jpg", 1408, 768)
    pcw, pch = pact_sheet.w // 4, pact_sheet.h // 2
    p_se = key_magenta_sprite(pact_sheet.crop(1 * pcw, 0, pcw, pch), keep_shadow=True)
    p_s = key_magenta_sprite(pact_sheet.crop(2 * pcw, pch, pcw, pch), keep_shadow=True)
    p_n = key_magenta_sprite(pact_sheet.crop(2 * pcw, 0, pcw, pch), keep_shadow=True)
    p_nw = key_magenta_sprite(pact_sheet.crop(3 * pcw, 0, pcw, pch), keep_shadow=True)
    p_e = key_magenta_sprite(pact_sheet.crop(0 * pcw, pch, pcw, pch), keep_shadow=True)
    pact_dirs = {
        "SE": p_se, "S": p_s, "SW": p_se.flip_h(), "W": p_e.flip_h(),
        "NW": p_nw, "N": p_n, "NE": p_nw.flip_h(), "E": p_e,
    }

    for rbase, dmap, fcol in (
        (0, striker_dirs, (72, 232, 255)),
        (2, pact_dirs, (255, 180, 56)),
    ):
        for idx, dname in enumerate(DIR8_ORDER):
            raw = dmap[dname]
            slot = fit_sprite_to_slot(raw, cell, cell, pad=8, anchor_mode="bottom")
            atlas.blit_replace(slot, idx * cell, rbase * cell)
            fire_slot = _add_muzzle_flash(slot, dname, fcol)
            atlas.blit_replace(fire_slot, idx * cell, (rbase + 1) * cell)

    atlas.save_png(OUT_DIR / "infantry_atlas.png")
    return {
        "file": "res://assets/sprites/infantry_atlas.png",
        "size": [1024, 512],
        "frame_size": [128, 128],
        "dir_order": list(DIR8_ORDER),
        "units": {
            "infantry_aegis": {"row_idle": 0, "row_fire": 1, "anchor": [0.5, 0.90]},
            "infantry_pact": {"row_idle": 2, "row_fire": 3, "anchor": [0.5, 0.90]},
        },
    }


# ---------------------------------------------------------------------------
# 7. Offline Battlefield Composite Preview (NOT a Godot Runtime Screenshot!)
# ---------------------------------------------------------------------------

def render_offline_preview(meta: dict) -> None:
    pw, ph = 1280, 720
    canvas = ImageRGBA(pw, ph)
    for i in range(0, pw * ph * 4, 4):
        canvas.data[i] = 22
        canvas.data[i + 1] = 28
        canvas.data[i + 2] = 34
        canvas.data[i + 3] = 255

    terrain = load_image_rgba(OUT_DIR / "terrain_atlas.png")
    ore_img = load_image_rgba(OUT_DIR / "ore_atlas.png")
    bld_img = load_image_rgba(OUT_DIR / "buildings_atlas.png")
    van_img = load_image_rgba(OUT_DIR / "vanguard_tank_atlas.png")
    iron_img = load_image_rgba(OUT_DIR / "ironclad_tank_atlas.png")
    harv_img = load_image_rgba(OUT_DIR / "harvester_atlas.png")
    inf_img = load_image_rgba(OUT_DIR / "infantry_atlas.png")
    exp_img = load_image_rgba(OUT_DIR / "explosion_atlas.png")

    t_rects = meta["terrain"]["tiles"]
    tw, th = 128, 64
    zoom = 0.72
    cam_x, cam_y = 0.0, 960.0

    def g2s(wx: float, wy: float, z: float = 0.0) -> tuple[int, int]:
        ix = (wx - wy) * (tw * 0.5)
        iy = (wx + wy) * (th * 0.5) - z * 20.0
        return int(round((ix - cam_x) * zoom + pw * 0.5)), int(round((iy - cam_y) * zoom + ph * 0.5))

    tile_cache = {
        k: terrain.crop(*v).resize_bilinear(max(1, int(round(v[2] * zoom))), max(1, int(round(v[3] * zoom))))
        for k, v in t_rects.items()
    }
    ore_sprites = [
        ore_img.crop(i * 128, 0, 128, 128).resize_bilinear(int(96 * zoom), int(96 * zoom))
        for i in range(4)
    ]

    W, H = 32, 32
    map_t = [["grass_a"] * W for _ in range(H)]
    map_z = [[0] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            map_t[y][x] = "grass_a" if (x * 3 + y * 5) % 3 == 0 else ("grass_wild" if (x + y) % 4 == 0 else "grass_b")
            if 29 <= x + y <= 31:
                map_t[y][x] = "water_a" if (x + y) % 2 == 0 else "water_b"
    for by in range(11, 21):
        for bx in range(11, 21):
            if 29 <= bx + by <= 31 and ((12 <= bx <= 14) or (17 <= bx <= 19)):
                map_t[by][bx] = "bridge_deck"
    # Clean connected asphalt approach road across the lower bridge
    for tx in range(10, 17):
        if not map_t[16][tx].startswith("water"):
            map_t[16][tx] = "road_ne_sw"
    for ty in range(11, 21):
        if not map_t[ty][13].startswith("water"):
            map_t[ty][13] = "road_nw_se"
    map_t[16][13] = "road_cross"
    ore_cells = set()
    for ocx, ocy in ((11, 20), (20, 10)):
        for oy in range(-1, 2):
            for ox in range(-1, 2):
                tx, ty = ocx + ox, ocy + oy
                if abs(ox) + abs(oy) <= 2 and map_t[ty][tx].startswith("grass"):
                    map_t[ty][tx] = "ore_ground"
                    ore_cells.add((tx, ty))

    for y in range(H):
        for x in range(W):
            sx, sy = g2s(x, y, map_z[y][x])
            sp = tile_cache[map_t[y][x]]
            canvas.blit_alpha(sp, sx - sp.w // 2, sy - sp.h // 2)
            if (x, y) in ore_cells:
                ospr = ore_sprites[(x * 3 + y * 5) % 4]
                canvas.blit_alpha(ospr, sx - ospr.w // 2, sy - int(ospr.h * 0.72))

    # Showcase ALL 5 buildings + all units + explosions in one clean diorama composition
    items = [
        (10.0 + 18.0, "bld", "hq_aegis", 10.0, 18.0),
        (7.5 + 16.0, "bld", "power_aegis", 7.5, 16.0),
        (12.5 + 14.0, "bld", "barracks_aegis", 12.5, 14.0),
        (19.0 + 11.0, "bld", "hq_pact", 19.0, 11.0),
        (21.5 + 14.5, "bld", "barracks_pact", 21.5, 14.5),
        # Aegis armor & harvester
        (11.5 + 19.5, "harv", 11.5, 19.5, 0),
        (14.0 + 17.0, "van", 14.0, 17.0, 7),
        (15.2 + 15.8, "van", 15.2, 15.8, 7),
        (13.5 + 15.8, "inf_a", 13.5, 15.8, 7),
        (14.3 + 15.2, "inf_a", 14.3, 15.2, 0),
        (13.2 + 17.4, "inf_a", 13.2, 17.4, 7),
        # Iron Pact armor & troopers
        (17.4 + 13.5, "iron", 17.4, 13.5, 3),
        (19.0 + 14.2, "iron", 19.0, 14.2, 3),
        (17.0 + 12.4, "inf_p", 17.0, 12.4, 3),
        (18.0 + 12.8, "inf_p", 18.0, 12.8, 2),
        (18.5 + 13.8, "inf_p", 18.5, 13.8, 3),
    ]
    items.sort(key=lambda t: t[0])

    for it in items:
        if it[1] == "bld":
            _, _, style, cx, cy = it
            bmeta = meta["buildings"]["buildings"][style]
            rx, ry, rw, rh = bmeta["rect"]
            sp = bld_img.crop(rx, ry, rw, rh).resize_bilinear(int(rw * zoom * 0.85), int(rh * zoom * 0.85))
            sx, sy = g2s(cx, cy)
            canvas.blit_alpha(sp, sx - int(sp.w * bmeta["anchor"][0]), sy - int(sp.h * bmeta["anchor"][1]))
        elif it[1] == "van":
            _, _, ux, uy, d = it
            sx, sy = g2s(ux, uy)
            sp = van_img.crop((d % 4) * 256, (d // 4) * 256, 256, 256).resize_bilinear(int(142 * zoom), int(142 * zoom))
            canvas.blit_alpha(sp, sx - sp.w // 2, sy - int(sp.h * 0.56))
        elif it[1] == "iron":
            _, _, ux, uy, d = it
            sx, sy = g2s(ux, uy)
            sp = iron_img.crop((d % 4) * 256, (d // 4) * 256, 256, 256).resize_bilinear(int(154 * zoom), int(154 * zoom))
            canvas.blit_alpha(sp, sx - sp.w // 2, sy - int(sp.h * 0.56))
        elif it[1] == "harv":
            _, _, ux, uy, d = it
            sx, sy = g2s(ux, uy)
            sp = harv_img.crop((d % 4) * 256, (d // 4) * 256, 256, 256).resize_bilinear(int(156 * zoom), int(156 * zoom))
            canvas.blit_alpha(sp, sx - sp.w // 2, sy - int(sp.h * 0.56))
        elif it[1] == "inf_a":
            _, _, ux, uy, d = it
            sx, sy = g2s(ux, uy)
            sp = inf_img.crop(d * 128, 128, 128, 128).resize_bilinear(int(56 * zoom), int(56 * zoom))
            canvas.blit_alpha(sp, sx - sp.w // 2, sy - int(sp.h * 0.90))
        elif it[1] == "inf_p":
            _, _, ux, uy, d = it
            sx, sy = g2s(ux, uy)
            sp = inf_img.crop(d * 128, 384, 128, 128).resize_bilinear(int(56 * zoom), int(56 * zoom))
            canvas.blit_alpha(sp, sx - sp.w // 2, sy - int(sp.h * 0.90))

    # Fireball explosion + drifting smoke over the bridge battle
    e1 = exp_img.crop(3 * 128, 0, 128, 128).resize_bilinear(int(148 * zoom), int(148 * zoom))
    esx, esy = g2s(16.2, 14.8)
    canvas.blit_alpha(e1, esx - e1.w // 2, esy - int(e1.h * 0.58))
    e2 = exp_img.crop(1 * 128, 128, 128, 128).resize_bilinear(int(116 * zoom), int(116 * zoom))
    esx2, esy2 = g2s(17.1, 13.6)
    canvas.blit_alpha(e2, esx2 - e2.w // 2, esy2 - int(e2.h * 0.65))

    canvas.save_png(PREVIEW_PATH)


def build_manifest(meta: dict) -> dict:
    created = "2026-12-29"
    common_license = {
        "creator": "Red Alert Reborn Original Asset Pipeline",
        "license": "Original Project Work — CC-BY-4.0 / Project Owner Owned",
        "commercial_use": True,
        "modification_allowed": True,
        "redistribution_allowed": True,
        "attribution": "Original art created exclusively for RED ALERT REBORN.",
    }
    atlas_specs = [
        ("terrain_temperate_atlas", "assets/sprites/terrain_atlas.png", "terrain_atlas", [512, 512],
         "original_ai_assisted", "assets/source/terrain_grass.jpg"),
        ("ore_patch_golden_atlas", "assets/sprites/ore_atlas.png", "resource_atlas", [512, 128],
         "original_ai_assisted", "assets/source/ore_patch.jpg"),
        ("stage1_buildings_atlas", "assets/sprites/buildings_atlas.png", "building_atlas", [1024, 1024],
         "original_ai_assisted", "assets/source/aegis_command_hub.jpg"),
        ("vfx_explosion_16f_atlas", "assets/sprites/explosion_atlas.png", "vfx_atlas", [512, 512],
         "original_ai_assisted", "assets/source/explosion_sheet.jpg"),
        ("unit_vanguard_tank_8dir", "assets/sprites/vanguard_tank_atlas.png", "unit_vehicle_atlas", [1024, 512],
         "original_ai_assisted", "assets/source/vanguard_8dir.jpg"),
        ("unit_ironclad_tank_8dir", "assets/sprites/ironclad_tank_atlas.png", "unit_vehicle_atlas", [1024, 512],
         "original_ai_assisted", "assets/source/ironclad_8dir.jpg"),
        ("unit_harvester_8dir", "assets/sprites/harvester_atlas.png", "unit_vehicle_atlas", [1024, 512],
         "original_ai_assisted", "assets/source/harvester_8dir.jpg"),
        ("unit_infantry_8dir_2state", "assets/sprites/infantry_atlas.png", "unit_infantry_atlas", [1024, 512],
         "original_ai_assisted", "assets/source/striker_8dir.jpg"),
        ("stage6_buildings_atlas", "assets/sprites/buildings_stage6_atlas.png", "building_atlas", [1024, 512],
         "original_ai_assisted", "assets/source/aegis_radar_dome.jpg"),
    ]
    assets = []
    for aid, rel_path, category, dims, status, src_ref in atlas_specs:
        full = ROOT / rel_path
        assets.append({
            "id": aid,
            "category": category,
            "filename": rel_path,
            "dimensions": dims,
            "source": "RED ALERT REBORN offline dimetric baking pipeline (tools/bake_isometric_assets.py)",
            **common_license,
            "sha256": sha256_file(full),
            "origin_status": status,
            "source_model_ref": src_ref,
            "baked_texture_ref": rel_path,
            "created_date": created,
        })

    meta_rel = "assets/sprites/atlases_meta.json"
    assets.append({
        "id": "atlases_frame_metadata",
        "category": "metadata",
        "filename": meta_rel,
        "source": "Generated by tools/bake_isometric_assets.py",
        **common_license,
        "sha256": sha256_file(ROOT / meta_rel),
        "origin_status": "original",
        "baked_texture_ref": "assets/sprites/buildings_atlas.png",
        "created_date": created,
    })

    manifest = {
        "schema_version": "1.0.0",
        "project": "RED ALERT REBORN",
        "stage": "Stage 6 — 4-Tab Sidebar, Power Gauge, Radar Dome, Arc Spire & Iron Bunker Turret",
        "projection": "2:1 dimetric (128x64 HD tile, NW sun light vector)",
        "generated_at": created,
        "assets": assets,
    }
    MANIFEST_PATH.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def main() -> int:
    t0 = time.monotonic()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    print("=== Red Alert Reborn — Offline HD Dimetric Baking Pipeline ===")

    print("[1/7] Baking terrain_atlas.png (512x512, seamless meadow + shorelines + auto-tiles)...")
    terrain_meta = build_terrain_atlas()

    print("[2/7] Baking ore_atlas.png (512x128, 4 golden crystal stages)...")
    ore_meta = build_ore_atlas()

    print("[3/7] Baking buildings_atlas.png (1024x1024, 8 dedicated structures)...")
    bld_meta = build_buildings_atlas()

    print("[4/7] Baking explosion_atlas.png (512x512, 16 RGBA frames)...")
    exp_meta = build_explosion_atlas()

    print("[5/7] Baking vanguard_tank_atlas.png (8-dir HD painted)...")
    van_meta = build_vehicle_8dir_atlas("vanguard_8dir.jpg", "vanguard_tank_atlas.png", 212)

    print("[6/7] Baking ironclad_tank_atlas.png & harvester_atlas.png (8-dir HD painted)...")
    iron_meta = build_vehicle_8dir_atlas("ironclad_8dir.jpg", "ironclad_tank_atlas.png", 218)
    harv_meta = build_vehicle_8dir_atlas("harvester_8dir.jpg", "harvester_atlas.png", 220)

    print("[7/8] Baking infantry_atlas.png (2 units x 8 dir x idle/fire HD painted)...")
    inf_meta = build_infantry_atlas()

    print("[8/8] Baking buildings_stage6_atlas.png (1024x512, 3 dedicated Stage 6 structures)...")
    bld6_meta = build_buildings_stage6_atlas()

    meta = {
        "schema_version": "1.4.0",
        "projection": "2:1 dimetric",
        "tile_width": 128,
        "tile_height": 64,
        "terrain": terrain_meta,
        "ore": ore_meta,
        "buildings": bld_meta,
        "buildings_stage6": bld6_meta,
        "explosion": exp_meta,
        "vehicles": {
            "tank_aegis": van_meta,
            "tank_pact": iron_meta,
            "harvester_aegis": harv_meta,
        },
        "infantry": inf_meta,
    }
    META_PATH.write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")

    build_manifest(meta)
    print("Rendering offline battlefield composite preview (docs/preview_stage1_battlefield.png)...")
    render_offline_preview(meta)
    print(f"Done in {time.monotonic() - t0:.2f}s.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
