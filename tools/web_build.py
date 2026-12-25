"""Builds the web version into build/web: python tools/web_build.py <godot>

The game has to open fast on a slow connection, so the first download holds only what the first picture needs:
- the engine is our own small build of Godot (web/engine, made by .github/workflows/web-engine.yml);
- the engine and the game are packed with xz, a third smaller than the gzip of GitHub Pages;
- the songs stay outside, as MP3, and the browser plays them while they arrive.
"""
import base64
import hashlib
import json
import lzma
import os
import re
import shutil
import subprocess
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WEB = ROOT / "web"
OUT = ROOT / "build/web"
ENGINE = WEB / "engine/godot.web.zip"
ENGINE_URL = "https://github.com/FilosofoCaucano/carga-brava/releases/download/web-engine-4.7.2/godot.web.zip"
PACKED = {"index.wasm": {"lc": 4, "lp": 0, "pb": 0}, "index.pck": {"lc": 4, "lp": 0, "pb": 0}}


def digest(data):
    return hashlib.sha256(data).hexdigest()


def get_engine():
    wanted = (WEB / "engine/godot.web.zip.sha256").read_text().split()[0]
    if not ENGINE.exists() or digest(ENGINE.read_bytes()) != wanted:
        print("Downloading the engine")
        ENGINE.write_bytes(urllib.request.urlopen(ENGINE_URL).read())
    if digest(ENGINE.read_bytes()) != wanted:
        sys.exit("The engine is not the one this version was tested with: see web/engine/godot.web.zip.sha256")


def export(godot):
    shutil.rmtree(OUT, ignore_errors=True)
    OUT.mkdir(parents=True)
    subprocess.run([godot, "--headless", "--path", str(ROOT), "--import"], check=True)
    subprocess.run([godot, "--headless", "--path", str(ROOT), "--export-release", "Web", str(OUT / "index.html")], check=True)


def pack(name, options):
    raw = (OUT / name).read_bytes()
    chain = [{"id": lzma.FILTER_LZMA2, "preset": 9 | lzma.PRESET_EXTREME, "dict_size": 1 << 25, **options}]
    data = lzma.compress(raw, format=lzma.FORMAT_XZ, check=lzma.CHECK_CRC32, filters=chain)
    (OUT / name).unlink()
    (OUT / f"{name}.xz").write_bytes(data)
    print(f"{name}: {len(raw):,} -> {len(data):,} bytes")
    return {"file": f"{name}.xz", "size": len(data), "hash": digest(data)[:12]}


def songs():
    (OUT / "music").mkdir()
    for song in sorted((ROOT / "assets/music").glob("*.ogg")):
        subprocess.run([os.environ.get("FFMPEG", "ffmpeg"), "-v", "error", "-i", song, "-map_metadata", "-1", "-b:a", "112k",
                        OUT / "music" / f"{song.stem}.mp3"], check=True)


def page(files):
    for name in ["xz.js", "cover.webp"]:
        shutil.copy(WEB / name, OUT)
    shutil.copy(ROOT / "assets/icon/icon-192.png", OUT / "icon.png")
    shutil.copy(ROOT / "docs/cover.jpg", OUT / "card.jpg")
    shutil.copy(ROOT / "docs/trailer.mp4", OUT)
    html = (OUT / "index.html").read_text("utf-8")
    html = html.replace("$FILES", json.dumps(files)).replace("$FONT", base64.b64encode((WEB / "page-font.woff2").read_bytes()).decode())
    for name in ["index.js", "xz.js", "cover.webp"]:
        html = html.replace(f'"{name}"', f'"{name}?v={digest((OUT / name).read_bytes())[:12]}"')
    if left := re.findall(r"\$(?:GODOT|FILES|FONT)\w*", html):
        sys.exit(f"Something was not filled in: {left}")
    (OUT / "index.html").write_text(html, "utf-8", newline="\n")


if __name__ == "__main__":
    get_engine()
    export(sys.argv[1])
    songs()
    page({name: pack(name, options) for name, options in PACKED.items()})
    total = sum(f.stat().st_size for f in OUT.glob("index*")) / 1e6
    print(f"First download: {total:.1f} MB")
