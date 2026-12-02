{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  qt6,
  ffmpeg,
}:
# Omacut is the video trimmer that quattro ships by default.
# omacut.desktop runs `omacut %f`.
stdenv.mkDerivation (finalAttrs: {
  pname = "omacut";
  version = "0.8.4";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "omacut";
    tag = "v${finalAttrs.version}";
    hash = "sha256-A85pIRlt4lE1sE3d8FNi9CPTmhu0cQf8Gdci1qHx0t8=";
  };

  nativeBuildInputs = [cmake qt6.wrapQtAppsHook];
  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtmultimedia
    qt6.qtwayland
  ];

  # The project has no install rules. Install the same files as the upstream
  # PKGBUILD by hand, from the CMake build directory.
  installPhase = ''
    runHook preInstall
    install -Dm755 omacut $out/bin/omacut
    install -Dm644 ../LICENSE $out/share/licenses/omacut/LICENSE
    install -Dm644 ../pkgbuild/omacut.svg $out/share/icons/hicolor/scalable/apps/omacut.svg
    install -Dm644 ../pkgbuild/omacut.desktop $out/share/applications/omacut.desktop
    runHook postInstall
  '';

  # Omacut runs ffprobe and ffmpeg to read, preview and cut videos. Arch gets
  # them from depends.
  qtWrapperArgs = [
    "--prefix PATH : ${lib.makeBinPath [ffmpeg]}"
  ];

  meta = {
    description = "Dead-simple video length trimmer built with Qt Quick and ffmpeg";
    homepage = "https://github.com/omacom/omacut";
    license = lib.licenses.mit;
    mainProgram = "omacut";
    platforms = lib.platforms.linux;
  };
})
