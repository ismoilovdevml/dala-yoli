#!/bin/sh
# Installs or updates Dala Yo'li on a Mac:
#   curl -fsSL https://raw.githubusercontent.com/ismoilovdevml/dala-yoli/main/install.sh | sh
# Removes it (saved games stay):
#   curl -fsSL https://raw.githubusercontent.com/ismoilovdevml/dala-yoli/main/install.sh | sh -s -- --uninstall
# No administrator password is needed. DALA_BASE (where the files are) and DALA_DIR (where the game goes) can be set for tests.
set -eu

main() {
	BASE="${DALA_BASE:-https://github.com/ismoilovdevml/dala-yoli/releases/latest/download}"
	FILE="dala-yoli-macos.zip"
	APP="Dala Yoli.app"
	DIR="${DALA_DIR:-/Applications}"
	[ -w "$DIR" ] || DIR="$HOME/Applications"

	if [ "$(uname -s)" != "Darwin" ]; then
		fail "this installer is for macOS. On Windows use install.ps1; on Linux run the game from source, see the README."
	fi
	if pgrep -f "$DIR/$APP/Contents/MacOS/" >/dev/null 2>&1; then
		fail "the game is running. Close it and run this command again."
	fi

	if [ "${1:-}" = "--uninstall" ]; then
		[ -d "$DIR/$APP" ] || fail "$DIR/$APP is not there."
		rm -rf "${DIR:?}/$APP"
		say "Removed $DIR/$APP. Saved games were kept."
		return
	fi

	mkdir -p "$DIR"
	free=$(df -Pm "$DIR" | awk 'NR == 2 { print $4 }')
	[ "$free" -ge 2500 ] || fail "2.5 GB of free disk space is needed, there are $free MB."

	# the work folder is next to the target, so that the last step is a plain rename
	TMP=$(mktemp -d "$DIR/.dala-yoli.XXXXXX")
	trap 'rm -rf "$TMP"' EXIT
	trap 'exit 1' INT TERM HUP

	say "Downloading Dala Yo'li (about 600 MB)..."
	curl -fL --retry 3 --progress-bar -o "$TMP/$FILE" "$BASE/$FILE" || fail "the download did not work. Check the connection and try again."
	curl -fsSL --retry 3 -o "$TMP/sums" "$BASE/SHA256SUMS" || fail "the checksums could not be downloaded."
	if [ ! -s "$TMP/$FILE" ] || [ ! -s "$TMP/sums" ]; then fail "the download is empty. Try again."; fi
	want=$(awk -v f="$FILE" '$2 == f { print $1 }' "$TMP/sums")
	have=$(shasum -a 256 "$TMP/$FILE" | awk '{ print $1 }')
	if [ -z "$want" ] || [ "$want" != "$have" ]; then fail "the file arrived damaged. Run the command again."; fi

	say "Installing..."
	ditto -x -k "$TMP/$FILE" "$TMP/new"
	codesign --verify --deep "$TMP/new/$APP" || fail "the app is damaged."
	if [ -d "$DIR/$APP" ]; then mv "$DIR/$APP" "$TMP/old"; fi
	if ! mv "$TMP/new/$APP" "$DIR/$APP"; then
		[ -d "$TMP/old" ] && mv "$TMP/old" "$DIR/$APP"
		fail "could not write to $DIR."
	fi
	say "Done: $DIR/$APP"
	say "Start it from Launchpad, or with: open \"$DIR/$APP\""
}

say() { printf '%s\n' "$*"; }
fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }

main "$@" # last line: a download cut short runs nothing
