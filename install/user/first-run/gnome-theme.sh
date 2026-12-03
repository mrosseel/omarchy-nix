# Omarchy-Nix: a no-op. Upstream sets the GTK theme, color scheme and icon
# theme here. Home Manager sets them (gtk and dconf.settings), and the theme
# switcher sets the icon theme of the current theme. Setting it here would
# replace the icons of the current theme.

exit 0
