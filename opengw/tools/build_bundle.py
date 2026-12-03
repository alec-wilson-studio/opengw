#!/usr/bin/env python3
"""Validate and assemble a reproducible OpenGW playtest bundle.

Usage:
    python3 tools/build_bundle.py --out <bundle-dir> [--engine <opengw-root>]
        [--relay <OpenTyria-bin>] [--toolbox-dll <OpenGWToolbox.dll>]
        [--dry-run] [--check]
"""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

DEFAULT_MSGDEFS = Path(os.environ.get("OPENGW_MSGDEFS", "OpenTyria/code/OpenTyria/msgdefs.h"))
DEFAULT_RELAY_REPO = Path(os.environ.get("OPENGW_RELAY_REPO", "../OpenTyria"))
MANIFEST_NAME = "BUNDLE_MANIFEST.json"
IGNORED_DIR_NAMES = {".godot", "__pycache__", ".git"}
IGNORED_FILE_NAMES = {".DS_Store"}


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def iter_tree_files(root: Path):
    """Yield (rel_posix, abs_path) sorted deterministically, skipping cache dirs and symlinks."""
    entries: list[tuple[str, Path]] = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = sorted(d for d in dirnames if d not in IGNORED_DIR_NAMES and not (Path(dirpath) / d).is_symlink())
        for name in sorted(filenames):
            if name in IGNORED_FILE_NAMES:
                continue
            full = Path(dirpath) / name
            if full.is_symlink():
                continue
            rel = full.relative_to(root).as_posix()
            entries.append((rel, full))
    entries.sort(key=lambda item: item[0])
    return entries


def atomic_copy(src: Path, dst: Path) -> None:
    """Copy src to dst via a sibling temp file + os.replace (avoids ETXTBSY on running binaries)."""
    dst.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{dst.name}.", dir=str(dst.parent))
    tmp_path = Path(tmp_name)
    try:
        os.close(fd)
        shutil.copy2(src, tmp_path)
        os.replace(tmp_path, dst)
    except BaseException:
        tmp_path.unlink(missing_ok=True)
        raise


def atomic_write_text(dst: Path, text: str) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{dst.name}.", dir=str(dst.parent))
    tmp_path = Path(tmp_name)
    try:
        os.close(fd)
        tmp_path.write_text(text, encoding="utf-8", newline="\n")
        os.replace(tmp_path, dst)
    except BaseException:
        tmp_path.unlink(missing_ok=True)
        raise


def hash_tree(root: Path) -> dict:
    """Compute a deterministic SHA256 digest over a directory tree."""
    tree_hash = hashlib.sha256()
    file_count = 0
    total_bytes = 0
    for rel, full in iter_tree_files(root):
        digest = sha256_file(full)
        size = full.stat().st_size
        tree_hash.update(f"{rel}\0{digest}\n".encode("utf-8"))
        file_count += 1
        total_bytes += size
    return {
        "type": "directory",
        "file_count": file_count,
        "total_bytes": total_bytes,
        "tree_sha256": tree_hash.hexdigest(),
    }


def file_record(path: Path) -> dict:
    return {
        "type": "file",
        "size": path.stat().st_size,
        "sha256": sha256_file(path),
    }


def git_info(repo_path: Path) -> dict | None:
    if not repo_path.exists():
        return None
    try:
        top = subprocess.run(
            ["git", "-C", str(repo_path), "rev-parse", "--show-toplevel"],
            capture_output=True, text=True, check=True,
        ).stdout.strip()
        sha = subprocess.run(
            ["git", "-C", str(repo_path), "rev-parse", "HEAD"],
            capture_output=True, text=True, check=True,
        ).stdout.strip()
        branch = subprocess.run(
            ["git", "-C", str(repo_path), "rev-parse", "--abbrev-ref", "HEAD"],
            capture_output=True, text=True, check=True,
        ).stdout.strip()
        status = subprocess.run(
            ["git", "-C", str(repo_path), "status", "--porcelain"],
            capture_output=True, text=True, check=True,
        ).stdout.strip()
        return {
            "root": top,
            "sha": sha,
            "branch": branch,
            "dirty": bool(status),
        }
    except (OSError, subprocess.CalledProcessError):
        return None


def resolve_engine_root(path: Path) -> Path:
    resolved = path.resolve()
    if (resolved / "godot").is_dir():
        return resolved
    if (resolved / "opengw" / "godot").is_dir():
        return resolved / "opengw"
    raise FileNotFoundError(f"engine root missing godot/: {resolved}")


def run_fmt_check(engine_root: Path, msgdefs: Path, wire_gd: Path) -> tuple[bool, str]:
    script = engine_root / "tools" / "wire" / "fmt_check.py"
    if not script.is_file():
        return False, f"fmt_check script missing: {script}"
    if not msgdefs.is_file():
        return False, f"msgdefs.c missing: {msgdefs}"
    if not wire_gd.is_file():
        return False, f"wire.gd missing: {wire_gd}"
    res = subprocess.run(
        [sys.executable, "-I", str(script), str(msgdefs), str(wire_gd)],
        capture_output=True, text=True,
    )
    out = (res.stdout + res.stderr).strip()
    return res.returncode == 0, out


def discover_dialog_ids(out_dir: Path | None, explicit: Path | None, toolbox_dll: Path | None = None) -> Path | None:
    if explicit is not None:
        return explicit
    candidates = []
    if toolbox_dll is not None:
        for parent in toolbox_dll.resolve().parents:
            cand = parent / "GWToolboxdll" / "OpenGW" / "DialogIds.generated.h"
            if cand.is_file():
                return cand
    if out_dir is not None:
        candidates.append(out_dir / "toolbox" / "DialogIds.generated.h")
    candidates.append(
        Path.home() / "Projects/games/modding/OpenGWToolbox/GWToolboxdll/OpenGW/DialogIds.generated.h"
    )
    for c in candidates:
        if c.is_file():
            return c
    return None


def run_dialog_ids_check(
    engine_root: Path, constants_json: Path, dialog_ids_path: Path | None
) -> tuple[bool, str]:
    script = engine_root / "tools" / "gen" / "dialog_ids.py"
    if not script.is_file():
        return False, f"dialog_ids script missing: {script}"
    if not constants_json.is_file():
        return False, f"constants.json missing: {constants_json}"

    if dialog_ids_path is not None:
        res = subprocess.run(
            [sys.executable, str(script), "--constants", str(constants_json), "--check", str(dialog_ids_path)],
            capture_output=True, text=True,
        )
        out = (res.stdout + res.stderr).strip()
        return res.returncode == 0, out

    # No external header found; verify generation + --check round-trip against constants.json
    with tempfile.TemporaryDirectory(prefix="opengw-dialog-ids-") as td:
        tmp_header = Path(td) / "DialogIds.generated.h"
        gen = subprocess.run(
            [sys.executable, str(script), "--constants", str(constants_json), "--out", str(tmp_header)],
            capture_output=True, text=True,
        )
        if gen.returncode != 0:
            return False, (gen.stdout + gen.stderr).strip()
        chk = subprocess.run(
            [sys.executable, str(script), "--constants", str(constants_json), "--check", str(tmp_header)],
            capture_output=True, text=True,
        )
        out = (chk.stdout + chk.stderr).strip()
        return chk.returncode == 0, f"{out} (round-trip; pass --dialog-ids to check an external header)"


def sync_directory(src: Path, dst: Path, dry_run: bool) -> dict[str, int]:
    src_files = dict(iter_tree_files(src))
    dst_files = dict(iter_tree_files(dst)) if dst.is_dir() else {}

    added = 0
    updated = 0
    unchanged = 0
    removed = 0

    for rel, src_path in src_files.items():
        dst_path = dst / rel
        if rel not in dst_files:
            added += 1
            if not dry_run:
                atomic_copy(src_path, dst_path)
        else:
            if src_path.stat().st_size != dst_path.stat().st_size or sha256_file(src_path) != sha256_file(dst_path):
                updated += 1
                if not dry_run:
                    atomic_copy(src_path, dst_path)
            else:
                unchanged += 1

    for rel, dst_path in dst_files.items():
        if rel not in src_files:
            removed += 1
            if not dry_run:
                dst_path.unlink(missing_ok=True)

    if not dry_run and dst.is_dir():
        for dirpath, dirnames, filenames in os.walk(dst, topdown=False):
            p = Path(dirpath)
            if p == dst or any(part in IGNORED_DIR_NAMES for part in p.relative_to(dst).parts):
                continue
            try:
                if not any(p.iterdir()):
                    p.rmdir()
            except OSError:
                pass

    return {"added": added, "updated": updated, "unchanged": unchanged, "removed": removed}


def copy_artifact(src: Path, dst: Path, dry_run: bool) -> str:
    if dst.is_file() and src.stat().st_size == dst.stat().st_size and sha256_file(src) == sha256_file(dst):
        return "unchanged"
    action = "update" if dst.exists() else "add"
    if not dry_run:
        atomic_copy(src, dst)
    return action


def build_manifest(
    engine_root: Path,
    out_dir: Path,
    godot_source: Path,
    relay_source: Path | None,
    toolbox_source: Path | None,
    dry_run: bool,
) -> dict:
    godot_dir = godot_source if dry_run else (out_dir / "engine" / "opengw" / "godot")
    artifacts: dict[str, dict] = {
        "engine/opengw/godot": hash_tree(godot_dir),
    }

    for rel in (
        "modules/bridge/constants.json",
        "modules/bridge/wire.gd",
    ):
        p = godot_dir / rel
        if p.is_file():
            artifacts[f"engine/opengw/godot/{rel}"] = file_record(p)

    relay_path = relay_source if (dry_run and relay_source is not None) else (out_dir / "server" / "OpenTyria")
    if relay_path.is_file():
        artifacts["server/OpenTyria"] = file_record(relay_path)

    toolbox_path = toolbox_source if (dry_run and toolbox_source is not None) else (out_dir / "toolbox" / "OpenGWToolbox.dll")
    if toolbox_path.is_file():
        artifacts["toolbox/OpenGWToolbox.dll"] = file_record(toolbox_path)

    git_meta: dict[str, dict] = {}
    ogw_git = git_info(engine_root)
    if ogw_git is not None:
        git_meta["opengw"] = ogw_git
    if relay_source is not None:
        relay_repo = relay_source.parent if git_info(relay_source.parent) is not None else DEFAULT_RELAY_REPO
        relay_git = git_info(relay_repo)
        if relay_git is not None:
            git_meta["relay"] = relay_git
    if toolbox_source is not None:
        tb_git = git_info(toolbox_source.parent)
        if tb_git is not None:
            git_meta["toolbox"] = tb_git

    return {
        "schema_version": 1,
        "built_at_utc": dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "git": git_meta,
        "artifacts": artifacts,
    }


def verify_bundle(
    engine_root: Path,
    out_dir: Path,
    msgdefs: Path,
    dialog_ids_explicit: Path | None,
) -> int:
    ok = True
    print(f"check bundle: {out_dir}")

    # 1. Wire format check (engine + bundle copy if present)
    engine_wire = engine_root / "godot" / "modules" / "bridge" / "wire.gd"
    fmt_ok, fmt_msg = run_fmt_check(engine_root, msgdefs, engine_wire)
    print(f"[{'OK' if fmt_ok else 'FAIL'}] fmt_check (engine): {fmt_msg}")
    ok = ok and fmt_ok

    bundle_wire = out_dir / "engine" / "opengw" / "godot" / "modules" / "bridge" / "wire.gd"
    if bundle_wire.is_file():
        bfmt_ok, bfmt_msg = run_fmt_check(engine_root, msgdefs, bundle_wire)
        print(f"[{'OK' if bfmt_ok else 'FAIL'}] fmt_check (bundle): {bfmt_msg}")
        ok = ok and bfmt_ok

    # 2. Dialog IDs check
    dialog_ids_path = discover_dialog_ids(out_dir, dialog_ids_explicit)
    constants_json = (
        out_dir / "engine" / "opengw" / "godot" / "modules" / "bridge" / "constants.json"
        if (out_dir / "engine" / "opengw" / "godot" / "modules" / "bridge" / "constants.json").is_file()
        else engine_root / "godot" / "modules" / "bridge" / "constants.json"
    )
    did_ok, did_msg = run_dialog_ids_check(engine_root, constants_json, dialog_ids_path)
    print(f"[{'OK' if did_ok else 'FAIL'}] dialog_ids: {did_msg}")
    ok = ok and did_ok

    # 3. Manifest verification
    manifest_path = out_dir / MANIFEST_NAME
    if not manifest_path.is_file():
        print(f"[FAIL] manifest missing: {manifest_path}")
        return 1

    try:
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        print(f"[FAIL] manifest unreadable: {exc}")
        return 1

    artifacts = manifest.get("artifacts")
    if not isinstance(artifacts, dict) or not artifacts:
        print("[FAIL] manifest has no artifacts map")
        return 1

    out_resolved = out_dir.resolve()
    for rel, spec in artifacts.items():
        target = (out_dir / rel).resolve()
        if not target.is_relative_to(out_resolved):
            print(f"[FAIL] unsafe artifact path outside bundle: {rel}")
            ok = False
            continue
        kind = spec.get("type")
        if kind == "directory":
            if not target.is_dir():
                print(f"[FAIL] missing directory: {rel}")
                ok = False
                continue
            actual = hash_tree(target)
            if actual["tree_sha256"] != spec.get("tree_sha256") or actual["file_count"] != spec.get("file_count"):
                print(
                    f"[FAIL] directory drift: {rel} "
                    f"(expected {spec.get('file_count')} files {str(spec.get('tree_sha256'))[:12]}, "
                    f"got {actual['file_count']} files {actual['tree_sha256'][:12]})"
                )
                ok = False
            else:
                print(f"[OK]   {rel} ({actual['file_count']} files, {actual['tree_sha256'][:12]})")
        elif kind == "file":
            if not target.is_file():
                print(f"[FAIL] missing file: {rel}")
                ok = False
                continue
            actual_sha = sha256_file(target)
            actual_size = target.stat().st_size
            if actual_sha != spec.get("sha256") or actual_size != spec.get("size"):
                print(
                    f"[FAIL] file drift: {rel} "
                    f"(expected {spec.get('size')} B {str(spec.get('sha256'))[:12]}, "
                    f"got {actual_size} B {actual_sha[:12]})"
                )
                ok = False
            else:
                print(f"[OK]   {rel} ({actual_size} B, {actual_sha[:12]})")
        else:
            print(f"[FAIL] unknown artifact type for {rel}: {kind}")
            ok = False

    return 0 if ok else 1


def assemble_bundle(
    engine_root: Path,
    out_dir: Path,
    relay_path: Path | None,
    toolbox_dll: Path | None,
    msgdefs: Path,
    dialog_ids_explicit: Path | None,
    dry_run: bool,
    skip_checks: bool,
) -> int:
    if relay_path is not None and not relay_path.is_file():
        print(f"FAIL relay binary not found: {relay_path}", file=sys.stderr)
        return 1
    if toolbox_dll is not None and not toolbox_dll.is_file():
        print(f"FAIL toolbox dll not found: {toolbox_dll}", file=sys.stderr)
        return 1

    if not skip_checks:
        wire_gd = engine_root / "godot" / "modules" / "bridge" / "wire.gd"
        fmt_ok, fmt_msg = run_fmt_check(engine_root, msgdefs, wire_gd)
        print(f"[{'OK' if fmt_ok else 'FAIL'}] fmt_check: {fmt_msg}")
        if not fmt_ok:
            return 1

        dialog_ids_path = discover_dialog_ids(out_dir, dialog_ids_explicit, toolbox_dll)
        constants_json = engine_root / "godot" / "modules" / "bridge" / "constants.json"
        did_ok, did_msg = run_dialog_ids_check(engine_root, constants_json, dialog_ids_path)
        print(f"[{'OK' if did_ok else 'FAIL'}] dialog_ids: {did_msg}")
        if not did_ok:
            return 1

    mode = "DRY-RUN" if dry_run else "BUILD"
    print(f"[{mode}] target bundle: {out_dir}")

    src_godot = engine_root / "godot"
    dst_godot = out_dir / "engine" / "opengw" / "godot"
    stats = sync_directory(src_godot, dst_godot, dry_run=dry_run)
    print(
        f"[{mode}] godot/ -> {dst_godot} "
        f"(+{stats['added']} ~{stats['updated']} ={stats['unchanged']} -{stats['removed']})"
    )

    if relay_path is not None:
        dst_relay = out_dir / "server" / "OpenTyria"
        act = copy_artifact(relay_path, dst_relay, dry_run=dry_run)
        print(f"[{mode}] relay -> {dst_relay} ({act})")

    if toolbox_dll is not None:
        dst_dll = out_dir / "toolbox" / "OpenGWToolbox.dll"
        act = copy_artifact(toolbox_dll, dst_dll, dry_run=dry_run)
        print(f"[{mode}] toolbox -> {dst_dll} ({act})")

    manifest = build_manifest(
        engine_root=engine_root,
        out_dir=out_dir,
        godot_source=src_godot,
        relay_source=relay_path,
        toolbox_source=toolbox_dll,
        dry_run=dry_run,
    )
    manifest_path = out_dir / MANIFEST_NAME
    manifest_text = json.dumps(manifest, indent=2, sort_keys=True) + "\n"
    if dry_run:
        print(f"[DRY-RUN] would write {manifest_path}:")
        print(manifest_text.rstrip())
    else:
        atomic_write_text(manifest_path, manifest_text)
        print(f"[BUILD] wrote {manifest_path} ({len(manifest['artifacts'])} artifacts)")

    return 0


def parse_args(argv: list[str]) -> argparse.Namespace:
    default_engine = Path(__file__).resolve().parents[1]
    ap = argparse.ArgumentParser(description="Validate and assemble an OpenGW playtest bundle.")
    ap.add_argument("--engine", type=Path, default=default_engine, help="Path to opengw root (default: repo opengw/)")
    ap.add_argument("--toolbox-dll", type=Path, default=None, help="Optional path to OpenGWToolbox.dll")
    ap.add_argument("--relay", type=Path, default=None, help="Optional path to OpenTyria relay binary")
    ap.add_argument("--out", type=Path, required=True, help="Target playtest bundle directory")
    ap.add_argument("--check", action="store_true", help="Verify existing bundle manifest + wire/dialog checks")
    ap.add_argument("--dry-run", action="store_true", help="Show planned sync and manifest without writing files")
    ap.add_argument("--msgdefs", type=Path, default=DEFAULT_MSGDEFS, help="Path to OpenTyria msgdefs.c")
    ap.add_argument("--dialog-ids", type=Path, default=None, help="Optional path to DialogIds.generated.h")
    ap.add_argument("--skip-checks", action="store_true", help="Skip fmt_check and dialog_ids checks during build")
    return ap.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(sys.argv[1:] if argv is None else argv)
    try:
        engine_root = resolve_engine_root(args.engine)
    except FileNotFoundError as exc:
        print(f"FAIL {exc}", file=sys.stderr)
        return 1

    if args.check:
        return verify_bundle(
            engine_root=engine_root,
            out_dir=args.out,
            msgdefs=args.msgdefs,
            dialog_ids_explicit=args.dialog_ids,
        )

    return assemble_bundle(
        engine_root=engine_root,
        out_dir=args.out,
        relay_path=args.relay,
        toolbox_dll=args.toolbox_dll,
        msgdefs=args.msgdefs,
        dialog_ids_explicit=args.dialog_ids,
        dry_run=args.dry_run,
        skip_checks=args.skip_checks,
    )


if __name__ == "__main__":
    sys.exit(main())
