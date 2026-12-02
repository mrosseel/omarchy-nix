{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  pkg-config,
  wayland-scanner,
  wayland-protocols,
  wayland,
  qt6,
  ffmpeg,
  wl-clipboard,
}:
# Omaview is the picture viewer and media player that replaces imv and mpv in
# quattro. omaview.desktop runs `omaview open %F`.
stdenv.mkDerivation (finalAttrs: {
  pname = "omaview";
  version = "0.1.2";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "omaview";
    tag = "v${finalAttrs.version}";
    hash = "sha256-+ZuJPfMCNDM2UT1+fXPCu9IAw3pn0HLzTJVa5MQ2SNs=";
  };

  nativeBuildInputs = [cmake pkg-config wayland-scanner qt6.wrapQtAppsHook];
  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtimageformats
    qt6.qtmultimedia
    qt6.qtsvg
    qt6.qtwayland
    wayland
    wayland-protocols
  ];

  # The CMake install rules put in the binary, desktop file, icon and licence,
  # as the PKGBUILD does by hand. The PKGBUILD also ships the README.
  postInstall = ''
    install -Dm644 ../README.md $out/share/doc/omaview/README.md
  '';

  # Omaview runs ffprobe and ffmpeg for video information, frames and
  # subtitles, and wl-copy to copy a picture. Arch gets them from depends.
  # wpctl (volume above 100%) and lp (printing) are optional on Arch too, so
  # Omaview finds them on the system PATH or does without.
  qtWrapperArgs = [
    "--prefix PATH : ${lib.makeBinPath [ffmpeg wl-clipboard]}"
  ];

  meta = {
    description = "Omarchy's picture viewer and media player";
    homepage = "https://github.com/omacom/omaview";
    license = lib.licenses.mit;
    mainProgram = "omaview";
    platforms = lib.platforms.linux;
  };
})
