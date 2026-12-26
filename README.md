# Chameleon AppImage

[![Release](https://github.com/Korkman/chameleon-appimage/actions/workflows/release.yml/badge.svg)](https://github.com/Korkman/chameleon-appimage/actions/workflows/release.yml)

[Chameleon](https://github.com/asvitkine/macemu/blob/master/Chameleon/README.md) by asvitkine combines the classic Macintosh emulators Basilisk II (68k Macs) and SheepShaver (PowerPC Macs) in one program, with a window to create, set up and start virtual Macs. This project packs it as an AppImage: one file that runs on most Linux desktops, with nothing to install.

Chameleon is new and changes quickly. **Work on copies of your disk images.** For the separate emulators, see [macemu-appimage-builder](https://github.com/Korkman/macemu-appimage-builder).

## What you need
- A 64-bit PC (x86_64) or 64-bit ARM computer (aarch64) running Linux with glibc 2.35 or newer. That includes Ubuntu 22.04, Debian 12 and Fedora 36, and everything newer. The ARM version has only been started in an emulator so far, not on a real ARM computer. Reports are welcome.
- `zenity` or `kdialog`, which show the dialogs to choose files. Most desktops have one of them.
- A ROM file of a Mac, and Mac OS on a CD or disk image. They are not included.

It needs neither administrator rights nor changed system settings.

## Usage
Download `Chameleon-x86_64.AppImage`, or `Chameleon-aarch64.AppImage` for ARM, from one of these:
- [Latest release](https://github.com/Korkman/chameleon-appimage/releases/latest): the same version as asvitkine's newest release.
- [Continuous release](https://github.com/Korkman/chameleon-appimage/releases/tag/continuous): the newest development version, updated daily if something changed.

Then:
```
chmod +x Chameleon-x86_64.AppImage
./Chameleon-x86_64.AppImage
```
This opens the launcher, where you create a virtual Mac ("New VM") or add an existing one ("Import"). To start a virtual Mac directly, give its folder:
```
./Chameleon-x86_64.AppImage ~/Macs/MyMac.sheepvm
```

### Installing (optional)
```
# copy it to ~/.local/bin and add a menu item
./Chameleon-x86_64.AppImage --install
# remove both, your virtual Macs are kept
~/.local/bin/Chameleon.AppImage --uninstall
# only a menu item, for the AppImage where it is now
./Chameleon-x86_64.AppImage --add-menu-item
./Chameleon-x86_64.AppImage --remove-menu-item
```

### Updating
Replace the file with the new one, or run the new one with `--install` again. [Gear Lever](https://flathub.org/apps/it.mijorus.gearlever) and [AppImageUpdate](https://github.com/AppImageCommunity/AppImageUpdate) can update it in place, to the next release or the next development version, depending on which one you have.

## Good to know
- **International keyboards:** if keys are mixed up, download [this keycodes file](https://raw.githubusercontent.com/Korkman/macemu-appimage-builder/main/keycodes), turn on "Use Raw Keycodes" in the settings of the virtual Mac and choose the file. It is not included, because Chameleon only finds it by its location.
- **Clipboard:** Chameleon does not share the clipboard with Linux yet.
- **Sandbox:** each virtual Mac can only access its own files, if your system supports it (Linux 5.13 and newer). If a disk or shared folder does not work, turn off "Sandbox" for that Mac to see whether this is the reason. The sandbox does not block the network in these builds.
- **Wayland:** Chameleon runs through XWayland by default. `SDL_VIDEODRIVER=wayland` selects native Wayland.
- **No FUSE:** if the AppImage does not start for this reason, run it with `--appimage-extract-and-run`.

## Reporting problems
Please report problems with the emulator to [asvitkine/macemu](https://github.com/asvitkine/macemu/issues), and problems with the AppImage [here](https://github.com/Korkman/chameleon-appimage/issues). If you are not sure, report them here. The emulator contains [small fixes](https://github.com/Korkman/macemu-chameleon#changes) which upstream does not have yet. `--version` shows the exact versions.

## Checking a download (optional)
`SHA256SUMS` in the release contains the checksum. The AppImage also has a signed attestation, which shows that it was built by this repository on GitHub:
```
gh attestation verify Chameleon-x86_64.AppImage -R Korkman/chameleon-appimage
```

## Building your own
See [BUILD.md](BUILD.md).

## AI usage disclosure
_Applies to this repository, which contains scripts to build the AppImage, not to Chameleon._

The scripts and fixes were written by AI with human guidance and review.
