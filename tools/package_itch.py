"""Package builds made by prepare_public_release.py for desktop and browser play."""

import hashlib
import json
import shutil
import tempfile
import zipfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
WORK = ROOT / "build/public-work"
PROJECT = WORK / "project"
RELEASE = WORK / "release"
OUTPUT = ROOT / "build/itchio"
# The bundled Godot notices are from release 4.7.2, revision ed1daf0bf.
NOTICES = (
    ROOT / "tools/itch-notices/Godot-LICENSE.txt",
    ROOT / "tools/itch-notices/Godot-COPYRIGHT.txt",
    PROJECT / "assets/distribution/fonts/DejaVu-LICENSE.txt",
    PROJECT / "assets/distribution/fonts/IBMPlexMono-OFL.txt",
    PROJECT / "assets/distribution/fonts/NanumGothic-OFL.txt",
    PROJECT / "assets/distribution/RELEASE-CREDITS.txt",
    PROJECT / "assets/strategic_map/panmunjom_strategic_map.json",
    PROJECT / "assets/strategic_map/panmunjom_waterways.json",
)


def make_zip(path, files):
    with zipfile.ZipFile(path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=5) as archive:
        for file in files:
            archive.write(file, file.name)


def install_archive(source, destination):
    if destination.is_file() and source.stat().st_size == destination.stat().st_size:
        with source.open("rb") as fresh, destination.open("rb") as current:
            if hashlib.file_digest(fresh, "sha256").digest() == hashlib.file_digest(current, "sha256").digest():
                return
    source.replace(destination)


def main():
    web = RELEASE / "web"
    site_files = ["index.html", "index.pck", "index.wasm", "index.js", "index.png", "index.icon.png",
                  "index.apple-touch-icon.png", "index.audio.worklet.js", "index.audio.position.worklet.js",
                  "loading-battle.jpg"]
    score = json.loads((PROJECT / "assets/audio/score/credits.json").read_text("utf-8"))
    site_files.extend(track["file"] for track in score["tracks"])
    for notice in NOTICES:
        shutil.copy2(notice, web / notice.name)
        site_files.append(notice.name)
    files = [web / name for name in site_files]
    sizes = [file.stat().st_size for file in files]
    if (len(files) > 1000 or any(len(file.name) > 240 for file in files)
            or max(sizes) > 200_000_000 or sum(sizes) > 500_000_000):
        raise ValueError("Web release exceeds itch.io archive limits")
    OUTPUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=RELEASE) as stage:
        web_archive = Path(stage) / "panmunjom-1976-web.zip"
        windows_archive = Path(stage) / "panmunjom-1976-windows.zip"
        make_zip(web_archive, files)
        make_zip(windows_archive, [RELEASE / "Panmunjom1976.exe", RELEASE / "Panmunjom1976.pck", *NOTICES])
        generic_web = Path(stage) / "Panmunjom1976-Web.zip"
        shutil.copy2(web_archive, generic_web)
        install_archive(generic_web, RELEASE / generic_web.name)
        for archive in (web_archive, windows_archive):
            destination = OUTPUT / archive.name
            install_archive(archive, destination)
            print(f"{destination.name}  {destination.stat().st_size:,} bytes")


if __name__ == "__main__":
    main()
