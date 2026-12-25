ARG BASE_IMAGE="docker.io/library/ubuntu:jammy"
ARG MACEMU_SOURCE="git"
FROM $BASE_IMAGE AS buildenv
# 22.04 is the oldest Ubuntu with the kernel headers for the sandbox of Chameleon (linux/landlock.h)

ENV DEBIAN_FRONTEND="noninteractive"
SHELL [ "/bin/bash", "-c" ]

RUN echo 'Acquire::Retries "10";' > /etc/apt/apt.conf.d/99retries
# packages as they were at this time (e.g. 20261225T120000Z), empty for the current ones
ARG SNAPSHOT=""
RUN if [ -n "$SNAPSHOT" ]; then \
	sed -i -E "s#http://(archive|security|ports)\.ubuntu\.com/ubuntu(-ports)?/?#https://snapshot.ubuntu.com/ubuntu/$SNAPSHOT/#" /etc/apt/sources.list && \
	echo 'Acquire::Check-Valid-Until "false";' > /etc/apt/apt.conf.d/50snapshot && \
	! grep -E '^deb ' /etc/apt/sources.list | grep -v "$SNAPSHOT"; \
fi
# The snapshots need https, but the image has no certificates yet. apt still checks the signatures.
RUN apt-get -o Acquire::https::Verify-Peer=false update && \
	apt-get -o Acquire::https::Verify-Peer=false -y --no-install-recommends install ca-certificates
RUN apt-get -y --no-install-recommends install \
	git wget file python3 perl \
	build-essential autoconf automake pkg-config meson ninja-build \
	desktop-file-utils zsync \
	# libdecor \
	libwayland-dev wayland-protocols libdbus-1-dev libcairo2-dev libpango1.0-dev \
	# SDL2 \
	libasound2-dev libpulse-dev libjack-dev libsndio-dev libpipewire-0.3-dev \
	libx11-dev libxext-dev libxrandr-dev libxcursor-dev libxfixes-dev libxi-dev libxss-dev \
	libxkbcommon-dev libdrm-dev libgbm-dev libgl1-mesa-dev libgles2-mesa-dev libegl1-mesa-dev \
	libudev-dev libibus-1.0-dev

# GitHub sometimes refuses downloads for a moment. wget does not retry on these errors by default
RUN echo "retry_on_http_error = 429,500,502,503,504" >> /etc/wgetrc

# linuxdeploy collects the libraries. Extracted, because there is no FUSE in the build. Empty: latest version, not checked
ARG PLATFORM="x86_64"
ARG LINUXDEPLOY_URL=""
ARG LINUXDEPLOY_SHA256=""
WORKDIR /opt
RUN wget -nv "${LINUXDEPLOY_URL:-https://github.com/linuxdeploy/linuxdeploy/releases/download/continuous/linuxdeploy-$PLATFORM.AppImage}" -O linuxdeploy.AppImage && \
	if [ -n "$LINUXDEPLOY_SHA256" ]; then echo "$LINUXDEPLOY_SHA256  linuxdeploy.AppImage" | sha256sum -c; fi && \
	chmod a+x linuxdeploy.AppImage && ./linuxdeploy.AppImage --appimage-extract > /dev/null && \
	mv squashfs-root linuxdeploy && rm linuxdeploy.AppImage
# the runtime is the part of an AppImage which mounts and starts it
ARG RUNTIME_URL=""
ARG RUNTIME_SHA256=""
RUN wget -nv "${RUNTIME_URL:-https://github.com/AppImage/type2-runtime/releases/download/continuous/runtime-$PLATFORM}" -O appimage-runtime && \
	if [ -n "$RUNTIME_SHA256" ]; then echo "$RUNTIME_SHA256  appimage-runtime" | sha256sum -c; fi

# SDL needs libdecor for title bars on Wayland desktops which do not draw them (GNOME)
WORKDIR /usr/local/src/libdecor
RUN git clone -q --depth 1 --branch 0.2.5 https://gitlab.freedesktop.org/libdecor/libdecor.git . && \
	meson setup build --prefix=/usr/local --libdir=lib --buildtype=release -Ddemo=false -Dgtk=disabled -Ddbus=enabled && \
	ninja -C build install && ldconfig

# SDL2 and not SDL3: Chameleon has 3D acceleration only with SDL2
WORKDIR /usr/local/src/sdl
RUN git clone -q --depth 1 --branch release-2.32.10 https://github.com/libsdl-org/SDL .
RUN ./configure --disable-static && make -j "$(nproc)" && make install && ldconfig



# local source
FROM buildenv AS source-local
COPY build/macemu /usr/local/src/macemu

# source from a repository
FROM buildenv AS source-git
ARG MACEMU_REPO=""
ARG MACEMU_COMMIT=""
WORKDIR /usr/local/src/macemu
RUN git init -q . && git remote add origin "$MACEMU_REPO" && \
	git fetch -q --depth 1 origin "$MACEMU_COMMIT" && git checkout -q FETCH_HEAD



FROM source-$MACEMU_SOURCE AS chameleon
ARG PLATFORM="x86_64"
ARG SKIP_TESTS="n"
COPY build/source-date.sh /build/

# Fixes which upstream does not have yet. The build stops if one does not apply: update it, or delete it if upstream
# has fixed the problem
COPY build/patches/ /build/patches/
WORKDIR /usr/local/src/macemu
RUN for patch in /build/patches/*.patch; do echo "$patch"; git apply --verbose "$patch" || exit 1; done

WORKDIR /usr/local/src/macemu/Chameleon/src/Unix
RUN ./autogen.sh --prefix=/usr | tee /tmp/configure.log
# fail if a feature is missing which is silently left out otherwise
RUN for feature in 'SDL major version .* SDL2' 'OS Sandboxing .* yes' 'gfxaccel .* yes' 'PPC JIT compiler .* yes'; do \
		grep -E "$feature" /tmp/configure.log || { echo "FAILED configure: $feature"; exit 1; }; \
	done && \
	# configure probes this memory address on the build host. It must not depend on it \
	grep -x '#define NATMEM_OFFSET 0x400000000000' config.h
RUN SOURCE_DATE_EPOCH="$(/build/source-date.sh)" make -j "$(nproc)"
# test_arm64_jit.py compares the PowerPC JIT with the interpreter, on x86_64 too
RUN [ "$SKIP_TESTS" = y ] || \
	(cd /usr/local/src/macemu && CXX=g++ python3 -m unittest -v tests/test_codegen_x86.py tests/test_fatal_fault_handler.py tests/test_arm64_jit.py)

COPY build/ /build/
ARG RELEASE_UPDATE_INFO=""
RUN /build/package.sh
RUN [ "$SKIP_TESTS" = y ] || /build/app-test.sh /output/Chameleon.AppImage



# only the result
FROM scratch
COPY --from=chameleon /output /
