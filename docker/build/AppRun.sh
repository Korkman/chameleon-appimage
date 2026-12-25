#! /bin/sh
# Starts Chameleon, or runs one of the options added by this AppImage.
# Does not set LD_LIBRARY_PATH, because Chameleon starts host programs (zenity, kdialog, xdg-open), which must not load
# the bundled libraries. Chameleon finds them by its RUNPATH.
{
	set -eu
	
	HERE=$(dirname "$(readlink -f "$0")")
	ID="org.macemu.Chameleon"
	DOC="$HERE/usr/share/doc/chameleon-appimage"
	APPIMAGE="${APPIMAGE:-$HERE/AppRun}"
	
	data_dir="${XDG_DATA_HOME:-$HOME/.local/share}"
	menu_file="$data_dir/applications/$ID.desktop"
	icon_file="$data_dir/icons/hicolor/256x256/apps/$ID.png"
	installed="$HOME/.local/bin/Chameleon.AppImage"
	
	# question, default answer
	confirm() {
		printf '%s ' "$1"
		read -r reply || reply=n
		case "${reply:-$2}" in y|Y) return 0 ;; esac
		return 1
	}
	# path of the AppImage
	add_menu_item() {
		mkdir -p "${menu_file%/*}" "${icon_file%/*}"
		cp "$HERE/usr/share/icons/hicolor/256x256/apps/$ID.png" "$icon_file"
		# quoted for the shell-like syntax of Exec, then for sed
		quoted=$(printf '%s' "$1" | sed -e 's/[\\"`$]/\\&/g' -e 's/\\/\\\\/g' -e 's/%/%%/g' -e 's/[\\&|]/\\&/g')
		sed -e "s|^Exec=.*|Exec=\"$quoted\"|" "$HERE/usr/share/applications/$ID.desktop" > "$menu_file"
		echo "Added the menu item $menu_file"
	}
	remove_menu_item() {
		rm -f "$menu_file" "$icon_file"
		echo "Removed the menu item"
	}
	
	case "${1:-}" in
		--install)
			if [ "$APPIMAGE" != "$installed" ]
			then
				[ ! -e "$installed" ] || confirm "$installed exists. Replace it? (Y/n)" y || exit 2
				mkdir -p "${installed%/*}"
				# a running AppImage must not be changed, so replace the file instead of writing to it
				cp "$APPIMAGE" "$installed.new"
				chmod +x "$installed.new"
				mv -f "$installed.new" "$installed"
				echo "Installed $installed"
			fi
			add_menu_item "$installed"
			exit
			;;
		--uninstall)
			confirm "Remove the menu item and $installed? Your virtual Macs are kept. (y/N)" n || exit 2
			remove_menu_item
			rm -f "$installed"
			echo "Removed $installed"
			exit
			;;
		--add-menu-item)
			add_menu_item "$APPIMAGE"
			exit
			;;
		--remove-menu-item)
			remove_menu_item
			exit
			;;
		--version)
			cat "$DOC/version"
			exit
			;;
		--help|-h)
			cat <<-HELP
				Options of the AppImage:
				  --install            copy it to ~/.local/bin and add a menu item
				  --uninstall          remove both
				  --add-menu-item      add a menu item for the AppImage where it is now
				  --remove-menu-item   remove the menu item
				  --version            show what the AppImage was built from
				  --appimage-help      more options, for example to extract it
				
			HELP
			;;
	esac
	
	# window decorations on Wayland desktops which do not draw them (GNOME)
	export LIBDECOR_PLUGIN_DIR="$HERE/usr/lib/libdecor/plugins-1"
	exec "$HERE/usr/lib/Chameleon" "$@"
}
