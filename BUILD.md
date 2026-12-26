# Building your own

You need Linux and [podman](https://podman.io/). Root is not required.
```
git clone https://github.com/Korkman/chameleon-appimage.git
cd chameleon-appimage
./compile
```
This deletes the contents of the directory `output` and puts the new AppImage there. The comments in [compile](compile) list the options, for example to build another version of the source. `./compile aarch64` builds for 64-bit ARM. On a PC, that needs qemu-user with binfmt support and is slow. Depending on the binfmt settings, qemu does not recognize AppImages as ARM programs, and the build stops when it runs linuxdeploy. The workflow "Compile" builds it on an ARM computer of GitHub instead, and attaches the result to the workflow run.

## How it works
- [docker/Dockerfile](docker/Dockerfile) compiles SDL2, libdecor and Chameleon in Ubuntu 22.04. Newer systems can run the result, older ones cannot. 22.04 is the oldest Ubuntu with the kernel headers for Chameleon's sandbox.
- The source is the branch `appimage` of [Korkman/macemu-chameleon](https://github.com/Korkman/macemu-chameleon). It follows the `master` of [asvitkine/macemu](https://github.com/asvitkine/macemu) and adds small fixes, which are described there. The branch `appimage-release` has the newest release of Chameleon with the same fixes: `MACEMU_REF=appimage-release ./compile`. To build asvitkine's version without them:
  ```
  MACEMU_REPO=https://github.com/asvitkine/macemu MACEMU_REF=master ./compile
  ```
- [package.sh](docker/build/package.sh) adds the libraries with linuxdeploy and packs the AppImage.
- [AppRun.sh](docker/build/AppRun.sh) starts Chameleon and handles the options for installing.

Two things differ from usual AppImages:
- **The program is in `usr/lib`.** Chameleon starts each virtual Mac in a sandbox which can only read system directories and the directory of the program. In `usr/bin`, it could not load the bundled libraries.
- **`LD_LIBRARY_PATH` is not set.** Chameleon starts programs of the host system, for example for file dialogs. They must not load the bundled libraries.

## Tests
The build stops if a test fails. `SKIP_TESTS=y ./compile` leaves them out.
- Chameleon's configuration must include the sandbox, the 3D acceleration and the JIT compiler. They would be left out silently otherwise.
- Chameleon's own tests for the JIT compilers and for crash handling run. The test of the x86 code generator is left out on ARM.
- [app-test.sh](docker/build/app-test.sh) checks the libraries and options of the finished AppImage.

They do not open a window or start Mac OS, so try a new build before relying on it.

## Releases
The workflow [release.yml](.github/workflows/release.yml) runs daily and builds the AppImages for both platforms if one of these is the case:
1. asvitkine has published a new release of Chameleon or edited the newest one. The AppImages become a release with the same tag, for example `chameleon-1.0`, and AppImage tools update them to the next release.
2. Otherwise, if the development version or the build files of this repository have changed. The AppImages replace those of the prerelease `continuous`.

If both are the case, the development version follows in the next run. Changes in this repository do not rebuild a release. To do that, or to include updated packages of Ubuntu only, start the workflow by hand and choose "release" or "continuous".

`sources.txt` in the release lists the exact versions of everything used in the build.

## Repeating the build of a release
Download `sources.txt` from the release, then:
```
git checkout $(sed -n 's/^BUILDER_COMMIT=//p' sources.txt)
INPUTS=sources.txt ./compile x86_64 # or aarch64
sha256sum output/Chameleon.AppImage
```
The checksum should be the one in `SHA256SUMS`.
