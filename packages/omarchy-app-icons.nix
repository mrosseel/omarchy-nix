{
  runCommand,
  imagemagick,
}:
# The application icons omarchy-settings installs into hicolor. Desktop files,
# web app and TUI launchers, and the dock name these icons by Icon=, so the
# packaged copies are the fallback under every icon set. The recipe follows the
# omarchy-settings PKGBUILD: an SVG goes to scalable, any other image is
# padded to a 256 and a 48 pixel square. icon.png is the Omarchy logo that
# os-release's LOGO=omarchy names.
runCommand "omarchy-app-icons" {nativeBuildInputs = [imagemagick];} ''
  apps=$out/share/icons/hicolor
  mkdir -p $apps/256x256/apps $apps/48x48/apps $apps/scalable/apps $out/share/pixmaps
  for icon in ${../applications/icons}/*; do
    icon_name=$(basename "$icon")
    icon_id=$(printf '%s\n' "''${icon_name%.*}" \
      | tr '[:upper:]' '[:lower:]' \
      | sed 's/[^[:alnum:]]\+/-/g; s/^-//; s/-$//')
    case "$icon_name" in
      *.svg)
        install -Dm644 "$icon" "$apps/scalable/apps/$icon_id.svg"
        ;;
      *)
        magick "$icon" -thumbnail 256x256 -background transparent -gravity center -extent 256x256 \
          "PNG32:$apps/256x256/apps/$icon_id.png"
        magick "$icon" -thumbnail 48x48 -background transparent -gravity center -extent 48x48 \
          "PNG32:$apps/48x48/apps/$icon_id.png"
        ;;
    esac
  done
  install -Dm644 ${../icon.png} $out/share/pixmaps/omarchy.png
  install -Dm644 ${../icon.png} $apps/256x256/apps/omarchy.png
''
