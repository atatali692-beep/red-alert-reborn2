#!/usr/bin/env python3
"""
RED ALERT REBORN — Asset Manifest, License & SHA-256 Validator (CI-Ready).

Usage:
    python3 RED_ALERT_REBORN/tools/validate_assets.py
    python3 RED_ALERT_REBORN/tools/validate_assets.py --manifest RED_ALERT_REBORN/assets/assets_manifest.json

Validates:
  1. Manifest schema & required top-level / per-asset fields
  2. File existence on disk (relative to project root RED_ALERT_REBORN/)
  3. Exact SHA-256 hash match for every registered asset
  4. Required license metadata (source, creator, license, commercial_use,
     modification_allowed, redistribution_allowed, attribution, origin_status)
  5. PNG header sanity (magic bytes, width, height, RGBA bit depth) for sprite assets
  6. Unregistered PNG files inside assets/sprites/ (catches orphan assets)
  7. Reference linkage (source_model_ref / baked_texture_ref existence if present)
"""

from __future__ import annotations

import argparse
import hashlib
import json
import struct
import sys
from pathlib import Path

REQUIRED_ASSET_FIELDS = (
    "id",
    "filename",
    "source",
    "creator",
    "license",
    "commercial_use",
    "modification_allowed",
    "redistribution_allowed",
    "attribution",
    "sha256",
    "origin_status",
)

ALLOWED_ORIGIN_STATUSES = {
    "original",
    "original_ai_assisted",
    "original_baked_from_procedural_voxel",
    "derived_verified_license",
    "third_party_verified_license",
}

FORBIDDEN_LICENSE_MARKERS = (
    "unknown",
    "proprietary",
    "ea ",
    "westwood",
    "copyrighted",
    "tbd",
    "unverified",
)

PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def inspect_png(path: Path) -> tuple[int, int, int, int]:
    """Return (width, height, bit_depth, color_type) from PNG IHDR chunk."""
    with path.open("rb") as f:
        sig = f.read(8)
        if sig != PNG_SIGNATURE:
            raise ValueError(f"Invalid PNG signature in {path}")
        length_bytes = f.read(4)
        chunk_type = f.read(4)
        if len(length_bytes) != 4 or chunk_type != b"IHDR":
            raise ValueError(f"Missing PNG IHDR header in {path}")
        ihdr = f.read(13)
        if len(ihdr) != 13:
            raise ValueError(f"Truncated PNG IHDR header in {path}")
        width, height, bit_depth, color_type = struct.unpack(">IIBB", ihdr[:10])
        return width, height, bit_depth, color_type


def validate(manifest_path: Path, project_root: Path) -> int:
    errors: list[str] = []
    warnings: list[str] = []

    if not manifest_path.is_file():
        print(f"[FAIL] Manifest not found: {manifest_path}", file=sys.stderr)
        return 1

    try:
        data = json.loads(manifest_path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        print(f"[FAIL] Invalid JSON in manifest: {exc}", file=sys.stderr)
        return 1

    for top_key in ("schema_version", "project", "assets"):
        if top_key not in data:
            errors.append(f"Missing top-level manifest field: {top_key}")

    assets = data.get("assets", [])
    if not isinstance(assets, list) or not assets:
        errors.append("Manifest 'assets' must be a non-empty list.")
        assets = []

    seen_ids: set[str] = set()
    registered_paths: set[Path] = set()
    total_vram_bytes = 0
    total_disk_bytes = 0

    for idx, entry in enumerate(assets):
        prefix = f"asset[{idx}] ({entry.get('id', 'UNKNOWN')})"
        for field in REQUIRED_ASSET_FIELDS:
            if field not in entry or entry[field] is None or entry[field] == "":
                errors.append(f"{prefix}: missing required field '{field}'")

        asset_id = str(entry.get("id", ""))
        if asset_id:
            if asset_id in seen_ids:
                errors.append(f"{prefix}: duplicate asset id '{asset_id}'")
            seen_ids.add(asset_id)

        origin_status = str(entry.get("origin_status", ""))
        if origin_status and origin_status not in ALLOWED_ORIGIN_STATUSES:
            errors.append(f"{prefix}: invalid origin_status '{origin_status}'")

        lic_lower = str(entry.get("license", "")).lower()
        for marker in FORBIDDEN_LICENSE_MARKERS:
            if marker in lic_lower:
                errors.append(f"{prefix}: forbidden/unverified license string '{entry.get('license')}'")

        if entry.get("commercial_use") is not True:
            errors.append(f"{prefix}: commercial_use must be true")
        if entry.get("redistribution_allowed") is not True:
            errors.append(f"{prefix}: redistribution_allowed must be true")

        filename = str(entry.get("filename", ""))
        if not filename:
            continue
        asset_path = (project_root / filename).resolve()
        try:
            asset_path.relative_to(project_root.resolve())
        except ValueError:
            errors.append(f"{prefix}: path escapes project root: {filename}")
            continue

        registered_paths.add(asset_path)

        if not asset_path.is_file():
            errors.append(f"{prefix}: file missing on disk: {filename}")
            continue

        disk_size = asset_path.stat().st_size
        total_disk_bytes += disk_size

        actual_hash = sha256_file(asset_path)
        expected_hash = str(entry.get("sha256", "")).lower()
        if actual_hash != expected_hash:
            errors.append(
                f"{prefix}: SHA-256 mismatch for {filename} "
                f"(expected {expected_hash[:12]}..., got {actual_hash[:12]}...)"
            )

        # Optional cross-reference checks
        for ref_key in ("source_model_ref", "baked_texture_ref"):
            ref_val = entry.get(ref_key)
            if ref_val:
                ref_path = (project_root / str(ref_val)).resolve()
                if not ref_path.is_file():
                    errors.append(f"{prefix}: {ref_key} points to missing file: {ref_val}")

        if asset_path.suffix.lower() == ".png":
            try:
                w, h, bit_depth, color_type = inspect_png(asset_path)
                if color_type != 6:
                    warnings.append(f"{prefix}: PNG color_type={color_type} (expected 6 RGBA)")
                est_rgba = w * h * 4
                total_vram_bytes += est_rgba
                meta_dims = entry.get("dimensions")
                if isinstance(meta_dims, list) and len(meta_dims) == 2:
                    if [w, h] != meta_dims:
                        errors.append(
                            f"{prefix}: PNG dimensions {[w, h]} != manifest {meta_dims}"
                        )
                print(
                    f"  [OK] {asset_id:32s} {w:4d}x{h:<4d} RGBA  "
                    f"disk={disk_size/1024:6.1f}KB  vram_raw={est_rgba/1024/1024:4.2f}MB  "
                    f"sha256={actual_hash[:12]}..."
                )
            except ValueError as exc:
                errors.append(f"{prefix}: {exc}")
        else:
            print(
                f"  [OK] {asset_id:32s} {'FILE':>9s}       "
                f"disk={disk_size/1024:6.1f}KB  sha256={actual_hash[:12]}..."
            )

    # Check for orphan PNGs under assets/sprites/
    sprites_dir = project_root / "assets" / "sprites"
    if sprites_dir.is_dir():
        for png_file in sorted(sprites_dir.glob("*.png")):
            if png_file.resolve() not in registered_paths:
                errors.append(
                    f"Unregistered sprite file in assets/sprites/: {png_file.relative_to(project_root)}"
                )

    print(
        f"\nSummary: {len(assets)} registered assets | "
        f"Disk: {total_disk_bytes/1024/1024:.2f} MB | "
        f"Uncompressed RGBA VRAM (baked PNGs): {total_vram_bytes/1024/1024:.2f} MB | "
        f"Est. ETC2/ASTC 4bpp: {(total_vram_bytes/8)/1024/1024:.2f} MB"
    )

    if warnings:
        for w_msg in warnings:
            print(f"[WARN] {w_msg}")

    if errors:
        print(f"\n[FAIL] {len(errors)} validation error(s):", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    print("[PASS] Asset manifest, licenses, SHA-256 hashes, and PNG headers verified.")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate Red Alert Reborn asset manifest.")
    default_root = Path(__file__).resolve().parent.parent
    parser.add_argument(
        "--project-root",
        type=Path,
        default=default_root,
        help="Path to RED_ALERT_REBORN directory",
    )
    parser.add_argument(
        "--manifest",
        type=Path,
        default=default_root / "assets" / "assets_manifest.json",
        help="Path to assets_manifest.json",
    )
    args = parser.parse_args()
    return validate(args.manifest.resolve(), args.project_root.resolve())


if __name__ == "__main__":
    raise SystemExit(main())
