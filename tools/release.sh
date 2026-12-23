#!/bin/bash
# Builds the downloads of a release from the committed files, on a Mac with the Godot 4.8 export templates:
#   tools/release.sh <new empty folder>          (about 6 GB; one at a time, Godot exports share a temporary folder)
# Makes dala-yoli-macos.zip, dala-yoli-windows.zip, SHA256SUMS and version.json there. A clean clone is used, so that cars that may not be passed on cannot slip in.
set -euo pipefail
OUT="${1:?usage: tools/release.sh <new empty folder>}"; REPO="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"; [ -z "$(ls -A "$OUT")" ] || { echo "$OUT is not empty" >&2; exit 1; }
git clone -q "$REPO" "$OUT/src"; cd "$OUT/src"
if [ -d "$REPO/.godot" ]; then rsync -a "$REPO/.godot" .; fi # the prepared textures: saves some ten minutes
godot --headless --path . --import > "$OUT/import.log" 2>&1
mkdir -p "$OUT/mac" "$OUT/win"
pids=()
godot --headless --path . --export-release macOS "$OUT/mac/game.zip" > "$OUT/mac.log" 2>&1 & pids+=($!)
godot --headless --path . --export-release Windows "$OUT/win/DalaYoli.exe" > "$OUT/win.log" 2>&1 & pids+=($!)
for p in "${pids[@]}"; do wait "$p" || { grep -hE "ERROR|error" "$OUT"/*.log | sort -u | head -20 >&2; exit 1; }; done

# Mac: a name without an apostrophe for the file; signed again after that, without a paid certificate
ditto -x -k "$OUT/mac/game.zip" "$OUT/mac/x"; rm "$OUT/mac/game.zip"; mv "$OUT"/mac/x/*.app "$OUT/mac/Dala Yoli.app"
cp -R LICENSE README.md licenses "$OUT/mac/Dala Yoli.app/Contents/Resources/" # credits of the models go with the game
codesign --force --deep --sign - --preserve-metadata=entitlements "$OUT/mac/Dala Yoli.app"; codesign --verify --deep --strict "$OUT/mac/Dala Yoli.app"
ditto -c -k --norsrc --keepParent "$OUT/mac/Dala Yoli.app" "$OUT/dala-yoli-macos.zip"

# Windows: the program, its data and an icon for the shortcuts
python3 - icon.png "$OUT/win/DalaYoli.ico" <<'P'
import struct, subprocess, sys, tempfile, os
d = tempfile.mkdtemp(); parts = []
for n in (16, 32, 48, 64, 128, 256): f = os.path.join(d, f"{n}.png"); subprocess.run(["sips", "-z", str(n), str(n), sys.argv[1], "--out", f], check=True, stdout=subprocess.DEVNULL); parts.append((n, open(f, "rb").read()))
at = 6 + 16 * len(parts); head = struct.pack("<HHH", 0, 1, len(parts)); body = b""
for n, b in parts: head += struct.pack("<BBBBHHII", n % 256, n % 256, 0, 0, 1, 32, len(b), at + len(body)); body += b
open(sys.argv[2], "wb").write(head + body)
P
cp -R LICENSE README.md licenses "$OUT/win/"
(cd "$OUT/win" && zip -q -r "$OUT/dala-yoli-windows.zip" .)
cd "$OUT"
for pck in win/DalaYoli.pck "mac/Dala Yoli.app/Contents/Resources/"*.pck; do
	found="$(LC_ALL=C grep -aoE 'assets/cars/(m4|porsche|mustang|cobra|lc250|lc300vx|jeep41|hummer)\.glb' "$pck" | sort -u || true)"
	if [ -n "$found" ]; then echo "cars that may not be passed on are in $pck: $found" >&2; exit 1; fi
done
for map in world tropics america isles; do # raw data does not travel by itself, see include_filter in export_presets.cfg
	for pck in win/DalaYoli.pck "mac/Dala Yoli.app/Contents/Resources/"*.pck; do
		want="$(cd src/assets && find "$map" -name '*.bin' -o -name '*.idx' | sort)"; have="$(LC_ALL=C grep -aoE "assets/$map/[A-Za-z0-9_]+\.(bin|idx)" "$pck" | sed 's/^assets.//' | sort -u)"
		if [ "$(printf '%s\n' "$want" | grep "^$map/" | sort)" != "$have" ]; then echo "map data of $map is missing in $pck" >&2; exit 1; fi
	done
done
version="$(sed -n 's/^config\/version="\(.*\)"$/\1/p' src/project.godot)"
printf '{"version": "%s", "dala-yoli-macos.zip": %s, "dala-yoli-windows.zip": %s}\n' "$version" "$(stat -f %z dala-yoli-macos.zip)" "$(stat -f %z dala-yoli-windows.zip)" > version.json; cat version.json # what installed games look at
shasum -a 256 dala-yoli-macos.zip dala-yoli-windows.zip > SHA256SUMS; ls -la ./*.zip; cat SHA256SUMS
