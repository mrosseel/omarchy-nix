{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  pkg-config,
  qt6,
  libpulseaudio,
  libjpeg_turbo,
  ffmpeg,
}:
# Monologue is the webcam recorder that quattro ships by default. Users start
# it from the app launcher (monologue.desktop).
stdenv.mkDerivation (finalAttrs: {
  pname = "monologue";
  version = "0.4.1";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "monologue";
    tag = "v${finalAttrs.version}";
    hash = "sha256-YksthuX2lXMYiYofvrlPElbiBB5p7g4eEEby8q13WLo=";
  };

  # bin/build runs cmake and cmake --build. The cmake hook does the same steps.
  nativeBuildInputs = [cmake pkg-config qt6.wrapQtAppsHook];
  # Monologue sets QT_MEDIA_BACKEND=ffmpeg. Arch splits that backend into
  # qt6-multimedia-ffmpeg. The nixpkgs qtmultimedia includes it.
  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtmultimedia
    qt6.qtsvg
    qt6.qtwayland
    libpulseaudio
    libjpeg_turbo
  ];

  # The project has no install target. Install the same files as the
  # upstream PKGBUILD by hand. The cmake hook builds in build/.
  installPhase = ''
    runHook preInstall
    install -Dm755 monologue $out/bin/monologue
    install -Dm644 ../LICENSE $out/share/licenses/monologue/LICENSE
    install -Dm644 ../pkgbuild/monologue.svg $out/share/icons/hicolor/scalable/apps/monologue.svg
    install -Dm644 ../pkgbuild/monologue.desktop $out/share/applications/monologue.desktop
    runHook postInstall
  '';

  # Monologue runs ffmpeg and ffprobe to encode and inspect clips, and shows
  # "unavailable" when it cannot find them. Arch gets them from depends.
  qtWrapperArgs = [
    "--prefix PATH : ${lib.makeBinPath [ffmpeg]}"
  ];

  meta = {
    description = "Simple, theme-synced webcam recorder for Omarchy";
    homepage = "https://github.com/omacom/monologue";
    license = lib.licenses.mit;
    mainProgram = "monologue";
    platforms = lib.platforms.linux;
  };
})
