#! /bin/bash
# Used by release.yml.
#   release.sh check              decides whether a new release is needed. Writes the outputs "build"
#                                 and "sources" to $GITHUB_OUTPUT, or prints them.
#   release.sh notes NEW [ OLD ]  prints the release notes for the sources.txt NEW, compared to the previous one
# sources.txt is attached to the release and records what it was built from. compile can repeat the build with it.
# Reads FORCE=true (release even if nothing changed) and GITHUB_TOKEN (optional) from the environment.
set -euo pipefail

cd "$(dirname "$(readlink -f "$0")")/.."
REPO="${GITHUB_REPOSITORY:-Korkman/chameleon-appimage}"
UPSTREAM="asvitkine/macemu"
SOURCE="Korkman/macemu-chameleon"

fail() { echo "::error::$*" >&2; exit 1; }
value() { sed -n "s/^$1=//p" "$2"; }

check() {
	local commit upstream key tmp
	commit=$(git ls-remote "https://github.com/$SOURCE" refs/heads/appimage | cut -f1)
	[ -n "$commit" ] || fail "$SOURCE has no branch appimage"
	# sync.sh in that repository writes the commit of upstream into the message
	upstream=$(curl -fsSL --retry 5 ${GITHUB_TOKEN:+-H "Authorization: Bearer $GITHUB_TOKEN"} \
		"https://api.github.com/repos/$SOURCE/commits/$commit" | jq -r .commit.message | sed -n 's/^Upstream: //p')
	[ -n "$upstream" ] || fail "$commit in $SOURCE does not name the commit of upstream"
	# everything in this repository which affects the build
	key=$(git ls-files -s compile docker | sha256sum | cut -c1-16)

	tmp=$(mktemp -d)
	cat > "$tmp/new" <<-SOURCES
		MACEMU_REPO=https://github.com/$SOURCE
		MACEMU_COMMIT=$commit
		UPSTREAM_COMMIT=$upstream
		BUILDER_REPO=https://github.com/$REPO
		BUILDER_COMMIT=$(git rev-parse HEAD)
		BUILD_KEY=$key
		SDL_VERSION=$(sed -n 's/.*--branch release-\([0-9.]*\) .*SDL.*/\1/p' docker/Dockerfile)
		UPDATE_INFO=gh-releases-zsync|${REPO%/*}|${REPO#*/}|continuous
	SOURCES
	curl -fsSL -o "$tmp/old" "https://github.com/$REPO/releases/download/continuous/sources.txt" || : > "$tmp/old"
	build=true
	if [ "$(value MACEMU_COMMIT "$tmp/old")" = "$commit" ] && [ "$(value BUILD_KEY "$tmp/old")" = "$key" ] && [ "${FORCE:-}" != true ]; then
		build=false
	fi
	echo "release needed: $build" >&2
	# the build uses the versions which are the latest ones now
	if [ "$build" = true ]; then
		docker/resolve-inputs.sh >> "$tmp/new"
	fi
	{
		echo "build=$build"
		echo "sources<<END_OF_SOURCES"
		cat "$tmp/new"
		echo "END_OF_SOURCES"
	} >> "${GITHUB_OUTPUT:-/dev/stdout}"
	rm -r "$tmp"
}

notes() {
	local new="$1" old="${2:-/dev/null}" macemu macemu_old upstream upstream_old builder builder_old
	macemu=$(value MACEMU_COMMIT "$new"); macemu_old=$(value MACEMU_COMMIT "$old")
	upstream=$(value UPSTREAM_COMMIT "$new"); upstream_old=$(value UPSTREAM_COMMIT "$old")
	builder=$(value BUILDER_COMMIT "$new"); builder_old=$(value BUILDER_COMMIT "$old")
	cat <<-NOTES
		This is an automated build of [Chameleon](https://github.com/$UPSTREAM/blob/master/Chameleon/README.md) as an AppImage for Linux, on 64-bit PCs (x86_64) and 64-bit ARM computers (aarch64, not tested on a real ARM computer yet). It contains the newest development version of the emulator, so work on copies of your disk images. The [README](https://github.com/$REPO#readme) explains how to use it.

		### Built from
		| | Version |
		|---|---|
		| asvitkine's macemu | [${upstream:0:8}](https://github.com/$UPSTREAM/commit/$upstream) |
		| with [small fixes](https://github.com/$SOURCE#changes) | [${macemu:0:8}](https://github.com/$SOURCE/commit/$macemu) |
		| This repository | [${builder:0:7}](https://github.com/$REPO/commit/$builder) |
		| SDL | $(value SDL_VERSION "$new") |
	NOTES
	if [ -n "$macemu_old" ]; then
		echo
		echo "### Changes since the previous build"
		if [ "$upstream_old" = "$upstream" ]; then
			echo "- asvitkine's macemu: none"
		else
			echo "- [asvitkine's macemu](https://github.com/$UPSTREAM/compare/$upstream_old...$upstream)"
		fi
		if [ "$macemu_old" != "$macemu" ]; then
			echo "- [Source with our fixes](https://github.com/$SOURCE/compare/$macemu_old...$macemu)"
		fi
		if [ "$builder_old" = "$builder" ]; then
			echo "- This repository: none"
		else
			echo "- [This repository](https://github.com/$REPO/compare/$builder_old...$builder)"
		fi
	fi
	cat <<-NOTES

		### Checking a download
		\`SHA256SUMS\` contains the checksum. The AppImages and \`sources.txt\`, which lists the exact versions of everything used in the build, also have a signed attestation, which shows that they were built by this repository on GitHub. Check them with the [GitHub CLI](https://cli.github.com/):
		\`\`\`
		gh attestation verify Chameleon-x86_64.AppImage -R $REPO
		\`\`\`
		[Repeating the build](https://github.com/$REPO/blob/$builder/BUILD.md#repeating-the-build-of-a-release) with \`sources.txt\` is meant to result in the same files.
	NOTES
}

case "${1:-}" in
	check) check ;;
	notes) shift; notes "$@" ;;
	*) echo "usage: release.sh check | notes NEW [ OLD ]" >&2; exit 2 ;;
esac
