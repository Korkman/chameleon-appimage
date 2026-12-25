#! /bin/bash
# Tests the finished AppImage. Does not open a window or start Mac OS.
# usage: app-test.sh APPIMAGE
set -eu

T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
cd "$T"
"$1" --appimage-extract > /dev/null
APP="$T/squashfs-root"
PASSED=0
FAILED=0
result() { # NAME EXPECTED ACTUAL
	if [ "$2" = "$3" ]; then
		PASSED=$((PASSED + 1))
	else
		FAILED=$((FAILED + 1))
		printf 'FAILED %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3"
	fi
}
has() { grep -qF -- "$2" <<< "$1" && echo yes || echo no; }

export HOME="$T/home" SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy
unset XDG_DATA_HOME DISPLAY WAYLAND_DISPLAY LD_LIBRARY_PATH
mkdir -p "$HOME" "$T/dir with \$pecial & chars"

### the program and its libraries
program=$(readlink -f "$APP/usr/bin/Chameleon")
libs=$(ldd "$program" | sed 's#/lib/\.\./lib/#/lib/#')
result "no missing libraries" "" "$(grep 'not found' <<< "$libs" || true)"
result "SDL is bundled" yes "$(has "$libs" "=> $APP/usr/lib/libSDL2-2.0.so.0")"
# in the sandbox, only these directories can be read (see package.sh)
result "libraries are readable in the sandbox" "" \
	"$(sed -nE 's/.*=> ([^ ]+) .*/\1/p' <<< "$libs" | xargs -n1 dirname | xargs -n1 readlink -f | sort -u | grep -vxE "$(dirname "$program")|/usr/lib(/.*)?" || true)"
result "libdecor plugin" "" "$(ldd "$APP"/usr/lib/libdecor/plugins-1/*.so | grep 'not found' || true)"
result "no build paths" "" "$(ldd "$program" | grep /usr/local || true)"

### options
run() { APPIMAGE="$T/dir with \$pecial & chars/Chameleon.AppImage" "$APP/AppRun" "$@" 2>&1 || echo "exit $?"; }
cp "$1" "$T/dir with \$pecial & chars/Chameleon.AppImage"
out=$(run --help)
result "help of the AppImage" yes "$(has "$out" --add-menu-item)"
result "help of Chameleon" yes "$(has "$out" --launcher)"
result "version" yes "$(has "$(run --version)" "Chameleon: ")"
result "arguments reach Chameleon" yes "$(has "$(run --nogui true)" "requires a VM bundle")"
menu="$HOME/.local/share/applications/org.macemu.Chameleon.desktop"
run --add-menu-item > /dev/null
result "menu item is valid" "" "$(desktop-file-validate "$menu" 2>&1 | grep -i error || true)"
result "menu item starts the AppImage" 'Exec="'"$T"'/dir with \\$pecial & chars/Chameleon.AppImage"' "$(grep ^Exec= "$menu")"
run --remove-menu-item > /dev/null
result "menu item removed" "" "$(find "$HOME/.local" -type f)"
run --install > /dev/null
result "installed" yes "$(cmp -s "$1" "$HOME/.local/bin/Chameleon.AppImage" && [ -x "$HOME/.local/bin/Chameleon.AppImage" ] && echo yes)"
result "menu item starts the installed AppImage" "Exec=\"$HOME/.local/bin/Chameleon.AppImage\"" "$(grep ^Exec= "$menu")"
echo y | run --uninstall > /dev/null
result "uninstalled" "" "$(find "$HOME/.local" -type f)"

echo "App test: $((PASSED + FAILED)) checks, $FAILED failed"
[ "$FAILED" = 0 ]
