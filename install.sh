#!/bin/sh
# Installs or updates Dala Yo'li on a Mac:
#   curl -fsSL https://raw.githubusercontent.com/ismoilovdevml/dala-yoli/main/install.sh | sh
# Removes it (saved games stay):
#   curl -fsSL https://raw.githubusercontent.com/ismoilovdevml/dala-yoli/main/install.sh | sh -s -- --uninstall
# No administrator password is needed. DALA_BASE (where the files are) and DALA_DIR (where the game goes) can be set for tests.
# The game updates itself with this script (scripts/update.gd): DALA_FROM is a folder with the files already downloaded, DALA_WAIT the
# process to wait for; the game is opened again at the end, the old one if something went wrong.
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
	if [ -n "${DALA_WAIT:-}" ]; then
		cd "$DIR" # the game was started inside the folder that is about to be replaced
		trap 'open "$DIR/$APP"' EXIT
		i=0; while kill -0 "$DALA_WAIT" 2>/dev/null && [ "$i" -lt 60 ]; do sleep 1; i=$((i + 1)); done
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
	[ "$free" -ge 3000 ] || fail "3 GB of free disk space is needed, there are $free MB."

	# the work folder is next to the target, so that the last step is a plain rename
	TMP=$(mktemp -d "$DIR/.dala-yoli.XXXXXX")
	trap 'rm -rf "$TMP"; [ -z "${DALA_WAIT:-}" ] || open "$DIR/$APP"' EXIT
	trap 'exit 1' INT TERM HUP

	if [ -n "${DALA_FROM:-}" ]; then
		mv "$DALA_FROM/$FILE" "$TMP/$FILE"
		mv "$DALA_FROM/SHA256SUMS" "$TMP/sums"
	else
		say "Downloading Dala Yo'li (about 900 MB)..."
		caffeinate -i -w $$ & # an idle Mac would fall asleep and drop the connection
		get "$BASE/$FILE" "$TMP/$FILE" --progress-bar || fail "the download did not work. Check the connection and try again."
		get "$BASE/SHA256SUMS" "$TMP/sums" -sS || fail "the checksums could not be downloaded."
	fi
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

# get URL FILE OPTION: goes on where a broken download stopped, and gives up after 8 tries in a row that brought nothing.
# Not curl --retry: with it the curl of macOS answers "ok" when the connection broke in the middle.
get() {
	tries=0; had=0
	until curl -fL -C - --connect-timeout 20 --speed-limit 1000 --speed-time 30 "$3" -o "$2" "$1"; do
		now=$(wc -c 2>/dev/null < "$2" || echo 0)
		if [ "$now" -gt "$had" ]; then tries=0; had=$now; else tries=$((tries + 1)); fi
		[ "$tries" -lt 8 ] || return 1
		say "The connection broke, going on..."; sleep 3
	done
}
say() { printf '%s\n' "$*"; }
fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }

main "$@" # last line: a download cut short runs nothing
