#! /bin/bash
# Used by release.yml.
#   release.sh check              decides what to build. Writes the outputs "build", "tag", "title" and "sources"
#                                 to $GITHUB_OUTPUT, or prints them.
#   release.sh notes NEW [ OLD ]  prints the release notes for the sources.txt NEW, compared to the previous one
# sources.txt is attached to the release and records what it was built from. compile can repeat the build with it.
# Reads BUILD and GITHUB_TOKEN (optional) from the environment. BUILD is one of
#   auto        the newest release of upstream if it is new or was edited, otherwise "continuous" if its source or the
#               build files of this repository changed (default)
#   release     the newest release of upstream, even if nothing changed
#   continuous  the development version, even if nothing changed
set -euo pipefail

cd "$(dirname "$(readlink -f "$0")")/.."
REPO="${GITHUB_REPOSITORY:-Korkman/chameleon-appimage}"
UPSTREAM="asvitkine/macemu"
SOURCE="Korkman/macemu-chameleon"

fail() { echo "::error::$*" >&2; exit 1; }
value() { sed -n "s/^$1=//p" "$2"; }
# Prints an answer of the GitHub API
api() { curl -fsSL --retry 5 ${GITHUB_TOKEN:+-H "Authorization: Bearer $GITHUB_TOKEN"} "https://api.github.com/$1"; }
# Prints the sources.txt of one of our releases, or nothing
published() { curl -fsSL --retry 5 "https://github.com/$REPO/releases/download/$1/sources.txt" || true; }

# Prints the commit of the source for the release $1 with the commit $2 of upstream, or fails if there is none yet.
# sync.sh in $SOURCE writes both into the message.
release_source() {
	local dir commit message
	commit=$(git ls-remote "https://github.com/$SOURCE" refs/heads/appimage-release | cut -f1)
	[ -n "$commit" ] || return 1
	dir=$(mktemp -d)
	git init -q --bare "$dir"
	git -C "$dir" fetch -q --depth 1 "https://github.com/$SOURCE" "$commit"
	message=$(git -C "$dir" log -1 --format=%B FETCH_HEAD)
	rm -rf "$dir"
	grep -qxF "Release: $1" <<< "$message" && grep -qxF "Upstream: $2" <<< "$message" || return 1
	echo "$commit"
}

check() {
	local mode="${BUILD:-auto}" tmp tag title build release updated="" upstream commit key
	# everything in this repository which affects the build
	key=$(git ls-files -s compile docker | sha256sum | cut -c1-16)

	tmp=$(mktemp -d)
	tag=""
	build=false
	if [ "$mode" != continuous ]; then
		release=$(api "repos/$UPSTREAM/releases?per_page=50" | jq -c '[.[]
			| select((.draft | not) and (.tag_name | test("^chameleon-[0-9A-Za-z._-]+$")))]
			| max_by(.published_at) // empty | {tag: .tag_name, updated: .updated_at}')
		if [ -n "$release" ]; then
			updated=$(jq -r .updated <<< "$release")
			release=$(jq -r .tag <<< "$release")
			# for annotated tags, the line with ^{} has the commit
			upstream=$(git ls-remote "https://github.com/$UPSTREAM" "refs/tags/$release" "refs/tags/$release^{}" | tail -n1 | cut -f1)
			[ -n "$upstream" ] || fail "$UPSTREAM has no tag $release"
			tag="$release"
			published "$tag" > "$tmp/old"
			if [ "$mode" = release ] || [ "$(value UPSTREAM_COMMIT "$tmp/old")" != "$upstream" ] ||
				[ "$(value UPSTREAM_RELEASE_UPDATED "$tmp/old")" != "$updated" ]; then
				if commit=$(release_source "$release" "$upstream"); then
					build=true
				else
					[ "$mode" != release ] || fail "the branch appimage-release of $SOURCE is not at $release yet"
					echo "::warning::the branch appimage-release of $SOURCE is not at $release yet, trying again in the next run" >&2
				fi
			fi
		elif [ "$mode" = release ]; then
			fail "$UPSTREAM has no release"
		fi
	fi
	if [ "$build" = true ]; then
		title="Chameleon ${tag#chameleon-}"
	else
		tag=continuous
		title="Continuous release (development version)"
		release=""
		updated=""
		commit=$(git ls-remote "https://github.com/$SOURCE" refs/heads/appimage | cut -f1)
		[ -n "$commit" ] || fail "$SOURCE has no branch appimage"
		# sync.sh in that repository writes the commit of upstream into the message
		upstream=$(api "repos/$SOURCE/commits/$commit" | jq -r .commit.message | sed -n 's/^Upstream: //p')
		[ -n "$upstream" ] || fail "$commit in $SOURCE does not name the commit of upstream"
		published continuous > "$tmp/old"
		if [ "$mode" = continuous ] || [ "$(value MACEMU_COMMIT "$tmp/old")" != "$commit" ] ||
			[ "$(value BUILD_KEY "$tmp/old")" != "$key" ]; then
			build=true
		fi
	fi
	echo "build needed: $build ($tag)" >&2
	cat > "$tmp/new" <<-SOURCES
		MACEMU_REPO=https://github.com/$SOURCE
		MACEMU_COMMIT=$commit
		UPSTREAM_COMMIT=$upstream
		UPSTREAM_RELEASE=$release
		UPSTREAM_RELEASE_UPDATED=$updated
		BUILDER_REPO=https://github.com/$REPO
		BUILDER_COMMIT=$(git rev-parse HEAD)
		BUILD_KEY=$key
		SDL_VERSION=$(sed -n 's/.*--branch release-\([0-9.]*\) .*SDL.*/\1/p' docker/Dockerfile)
		UPDATE_INFO=gh-releases-zsync|${REPO%/*}|${REPO#*/}|$([ "$tag" = continuous ] && echo continuous || echo latest)
	SOURCES
	# the build uses the versions which are the latest ones now
	if [ "$build" = true ]; then
		docker/resolve-inputs.sh >> "$tmp/new"
	fi
	{
		echo "build=$build"
		echo "tag=$tag"
		echo "title=$title"
		echo "sources<<END_OF_SOURCES"
		cat "$tmp/new"
		echo "END_OF_SOURCES"
	} >> "${GITHUB_OUTPUT:-/dev/stdout}"
	rm -r "$tmp"
}

notes() {
	local new="$1" old="${2:-/dev/null}" release version macemu macemu_old upstream upstream_old builder builder_old
	macemu=$(value MACEMU_COMMIT "$new"); macemu_old=$(value MACEMU_COMMIT "$old")
	upstream=$(value UPSTREAM_COMMIT "$new"); upstream_old=$(value UPSTREAM_COMMIT "$old")
	builder=$(value BUILDER_COMMIT "$new"); builder_old=$(value BUILDER_COMMIT "$old")
	release=$(value UPSTREAM_RELEASE "$new")
	if [ -n "$release" ]; then
		version="It contains [asvitkine's release $release](https://github.com/$UPSTREAM/releases/tag/$release). Chameleon is new, so work on copies of your disk images."
	else
		version="It contains the newest development version of the emulator, so work on copies of your disk images. For the last release, see [here](https://github.com/$REPO/releases/latest)."
	fi
	cat <<-NOTES
		This is an automated build of [Chameleon](https://github.com/$UPSTREAM/blob/master/Chameleon/README.md) as an AppImage for Linux, on 64-bit PCs (x86_64) and 64-bit ARM computers (aarch64, not tested on a real ARM computer yet). $version The [README](https://github.com/$REPO#readme) explains how to use it.

		### Built from
		| | Version |
		|---|---|
		| asvitkine's macemu | [${release:-${upstream:0:8}}](https://github.com/$UPSTREAM/commit/$upstream) |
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
