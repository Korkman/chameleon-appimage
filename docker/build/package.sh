#! /bin/bash
# Installs the compiled Chameleon into an AppDir, adds the libraries and packs it as /output/Chameleon.AppImage.
# Reads PLATFORM and RELEASE_UPDATE_INFO from the environment.
set -eu
set -o pipefail

SRC=/usr/local/src/macemu
ID=org.macemu.Chameleon
APPDIR=/build/AppDir
LINUXDEPLOY=/opt/linuxdeploy
export SOURCE_DATE_EPOCH="$(/build/source-date.sh)"

make -C "$SRC/Chameleon/src/Unix" install DESTDIR="$APPDIR"
strip "$APPDIR/usr/bin/Chameleon"

# libdecor and its plugin are loaded at runtime, see AppRun.sh
mkdir -p "$APPDIR/usr/lib/libdecor" "$APPDIR/usr/share/doc/chameleon-appimage"
cp -r /usr/local/lib/libdecor/plugins-1 "$APPDIR/usr/lib/libdecor/"

LD_LIBRARY_PATH=/usr/local/lib "$LINUXDEPLOY/AppRun" \
	--appdir "$APPDIR" \
	--executable "$APPDIR/usr/bin/Chameleon" \
	--desktop-file "$APPDIR/usr/share/applications/$ID.desktop" \
	--icon-file "$APPDIR/usr/share/icons/hicolor/256x256/apps/$ID.png" \
	--library /usr/local/lib/libdecor-0.so.0 \
	--deploy-deps-only "$APPDIR/usr/lib/libdecor/plugins-1/libdecor-cairo.so"

# The launcher starts each Mac as a child process in a sandbox. It can only read system directories and the directory
# which contains the program. So the program must be in the directory of the bundled libraries, or it does not start.
mv "$APPDIR/usr/bin/Chameleon" "$APPDIR/usr/lib/Chameleon"
ln -s ../lib/Chameleon "$APPDIR/usr/bin/Chameleon"

rm -f "$APPDIR/AppRun"
install -m 755 /build/AppRun.sh "$APPDIR/AppRun"

# licenses and versions
cp "$SRC/SheepShaver/COPYING" "$APPDIR/usr/share/doc/chameleon-appimage/COPYING.macemu"
cp "$SRC/BasiliskII/src/third_party/imgui/LICENSE.txt" "$APPDIR/usr/share/doc/chameleon-appimage/LICENSE.imgui"
cp /usr/local/src/libdecor/LICENSE "$APPDIR/usr/share/doc/chameleon-appimage/LICENSE.libdecor"
cp /usr/local/src/sdl/LICENSE.txt "$APPDIR/usr/share/doc/chameleon-appimage/LICENSE.SDL2"
{
	echo "Chameleon: $(git -C "$SRC" config --get remote.origin.url) $(git -C "$SRC" log -1 --format='%h (%cs)')"
	# the branch appimage names the commit of asvitkine/macemu in its message
	git -C "$SRC" log -1 --format=%B | sed -n 's/^Upstream: /based on: https:\/\/github.com\/asvitkine\/macemu /p'
	echo "AppImage: $(cat /build/version-builder)"
	echo "SDL $(sdl2-config --version), $(. /etc/os-release && echo "$PRETTY_NAME")"
} > "$APPDIR/usr/share/doc/chameleon-appimage/version"

# The same input results in the same file: all file times are the time of the source commit, and permissions do not
# depend on the umask used for the checkout
chmod -R u=rwX,go=rX "$APPDIR"
find "$APPDIR" -exec touch --no-dereference --date="@$SOURCE_DATE_EPOCH" {} +

# lets AppImage tools find updates (releases only)
if [ -n "${RELEASE_UPDATE_INFO:-}" ]; then
	export LDAI_UPDATE_INFORMATION="$RELEASE_UPDATE_INFO|Chameleon-$PLATFORM.AppImage.zsync"
fi
export LDAI_RUNTIME_FILE=/opt/appimage-runtime
mkdir -p /output
export LDAI_OUTPUT=/output/Chameleon.AppImage
"$LINUXDEPLOY/usr/bin/linuxdeploy-plugin-appimage" --appdir "$APPDIR"
touch --date="@$SOURCE_DATE_EPOCH" /output/Chameleon.AppImage
