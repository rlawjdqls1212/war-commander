"""Stage only the distributable game resources, then export the Windows and web builds."""

import argparse
import hashlib
import json
import re
import shutil
import subprocess
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
WORK = ROOT / "build/public-work"
PROJECT = WORK / "project"
RELEASE = WORK / "release"
RETIRED_SCRIPTS = {"bp1_terrain_profile", "campaign_terrain_profile", "campaign_map_backdrop", "source_combat_adapter"}
PATTERNS = (
    "project.godot", "export_presets.cfg", "icon.svg*", "icudt_godot.dat",
    "scenes/*.tscn", "scripts/*.gd", "scripts/*.gd.uid", "scripts/*.gdshader*", "shaders/*.gdshader*",
    "web/.gdignore", "web/index.shell.html", "web/loading-battle.jpg",
    "assets/distribution/**/*", "assets/effects/*.png*", "assets/translations/*.json",
    "assets/strategic_map/panmunjom_relief.png*", "assets/strategic_map/panmunjom_strategic_map.json",
    "assets/strategic_map/panmunjom_waterways.json", "assets/environment/buildings/*",
    "assets/environment/jsa_aerial.jpg*", "assets/environment/kaesong_city_aerial.jpg*",
    "assets/environment/kaesong_outskirts_aerial.jpg*", "assets/environment/meadow_ground.png*",
    "assets/audio/score/alert_*.ogg*", "assets/audio/score/credits.json",
    "assets/cinematics/menu_battle_poster.png*", "assets/cinematics/menu_battle_loop.ogv*",
    "assets/cinematics/briefing_intro.ogv*", "assets/cinematics/photo_edit.json",
    "assets/cinematics/cinematic_sources.json", "assets/cinematics/narration/timeline.json",
)


def stage_project():
    PROJECT.mkdir(parents=True, exist_ok=True)
    selected = set()
    for pattern in PATTERNS:
        for source in ROOT.glob(pattern):
            if not source.is_file() or source.name.split(".")[0] in RETIRED_SCRIPTS:
                continue
            relative = source.relative_to(ROOT)
            destination = PROJECT / relative
            selected.add(relative)
            destination.parent.mkdir(parents=True, exist_ok=True)
            if relative.as_posix() == "export_presets.cfg":
                text = source.read_text("utf-8").replace("binary_format/embed_pck=true", "binary_format/embed_pck=false")
                text = re.sub(r'^exclude_filter=.*$', 'exclude_filter="web/*"', text, flags=re.M)
                text = re.sub(r'^include_filter=.*$', 'include_filter="*.json, *.ogv, *.txt"', text, flags=re.M)
                # Let the exporter generate the executable icon from the project's vector icon.
                text = text.replace('application/icon="res://icon.ico"', 'application/icon=""')
                write_text_if_changed(destination, text)
            elif relative.as_posix() == "assets/audio/score/credits.json":
                manifest = json.loads(source.read_text("utf-8"))
                manifest.pop("archived_tracks", None)
                manifest["production"] = "Original music composed and synthesized for War Commander: Panmunjom 1976."
                write_text_if_changed(destination, json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")
            elif not destination.exists() or (source.stat().st_mtime_ns, source.stat().st_size) != (
                destination.stat().st_mtime_ns, destination.stat().st_size
            ):
                shutil.copy2(source, destination)
    # Only prune files created by an earlier run of this tool. Godot owns .godot/ and *.uid.
    previous = WORK / "stage-files.json"
    if previous.is_file():
        for name in set(json.loads(previous.read_text("utf-8"))) - {p.as_posix() for p in selected}:
            candidate = (PROJECT / name).resolve()
            if not candidate.is_relative_to(PROJECT.resolve()) or candidate == PROJECT.resolve():
                raise ValueError("Invalid path in previous staging manifest")
            candidate.unlink(missing_ok=True)
    write_text_if_changed(previous, json.dumps(sorted(p.as_posix() for p in selected), indent=2))
    return selected


def write_text_if_changed(destination, text):
    if not destination.is_file() or destination.read_text("utf-8") != text:
        destination.write_text(text, encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--windows-runner", type=Path, help="Unmodified Godot Windows GUI executable matching the export version")
    command = parser.add_mutually_exclusive_group()
    command.add_argument("--stage-only", action="store_true")
    command.add_argument("--import-only", action="store_true")
    args = parser.parse_args()
    files = stage_project()
    print(f"Staged {len(files)} source files in {PROJECT}", flush=True)
    if args.stage_only:
        return
    godot = [args.godot, "--headless", "--path", str(PROJECT)]
    subprocess.run([*godot, "--import"], check=True)
    if args.import_only:
        return
    web = RELEASE / "web"
    web.mkdir(parents=True, exist_ok=True)
    runner = args.windows_runner
    if runner is None:
        editor = Path(shutil.which(args.godot) or args.godot)
        runner = editor.with_name(editor.name.replace("_console.exe", ".exe"))
    if runner.suffix.lower() != ".exe" or not runner.is_file():
        parser.error("Specify the matching official Windows GUI executable with --windows-runner")
    # Keep the upstream Authenticode signature intact. Godot automatically opens its namesake PCK.
    subprocess.run([*godot, "--export-pack", "Windows Desktop", str(RELEASE / "Panmunjom1976.pck")], check=True)
    shutil.copy2(runner, RELEASE / "Panmunjom1976.exe")
    subprocess.run([*godot, "--export-release", "Web", str(web / "index.html")], check=True)
    shutil.copy2(PROJECT / "web/loading-battle.jpg", web)
    catalog = json.loads((PROJECT / "assets/audio/score/credits.json").read_text("utf-8"))
    for entry in catalog["tracks"]:
        shutil.copy2(PROJECT / "assets/audio/score" / entry["file"], web)
    # Reject an accidental divergence between the two exports before packaging.
    checksums = set()
    for pack in (web / "index.pck", RELEASE / "Panmunjom1976.pck"):
        with pack.open("rb") as stream:
            digest = hashlib.file_digest(stream, "sha256").hexdigest()
            print(pack.name, digest)
            checksums.add(digest)
    if len(checksums) != 1:
        raise ValueError("Desktop and web export produced different game packs")


if __name__ == "__main__":
    main()
