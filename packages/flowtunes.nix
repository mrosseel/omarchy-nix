{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  qt6,
  ffmpeg,
  bash,
  makeFontsConf,
  noto-fonts,
}:
# Flowtunes plays endless music in a genre the user picks, made by the music
# model that omarchy-local-ai runs. Users start it from the app launcher
# (flowtunes.desktop). It also shows up as an MPRIS player on the session bus.
stdenv.mkDerivation (finalAttrs: {
  pname = "flowtunes";
  version = "0.4.1";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "flowtunes";
    tag = "v${finalAttrs.version}";
    hash = "sha256-x9Hv7vNwqJFEcdngw72Snf2qmYp34nyi7HDvhCB7VPs=";
  };

  # bin/build runs cmake with CMAKE_BUILD_TYPE=Release and make. The cmake hook
  # does the same steps, and the PKGBUILD installs with `cmake --install`.
  nativeBuildInputs = [cmake qt6.wrapQtAppsHook];

  # Main.qml imports QtMultimedia. The binary does not link it, so it must be
  # in buildInputs for the wrapper to add its QML module and its ffmpeg media
  # backend (qt6-multimedia-ffmpeg on Arch) to the import and plugin paths.
  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtmultimedia
    qt6.qtshadertools
    qt6.qtsvg
    qt6.qtwayland
  ];

  # The PKGBUILD check() runs the tests on the offscreen platform with Noto
  # fonts and ffmpeg, which makes the test tone. The fake engine in the tests
  # has a /bin/bash shebang, which the build sandbox does not have, so point it
  # at the Nix store. The tests run before the wrapper exists, so give them the
  # Qt plugin and QML paths and the fonts here.
  postPatch = ''
    substituteInPlace tests/flowtunes_tests.cpp \
      --replace-fail '#!/bin/bash' '#!${lib.getExe bash}'
  '';

  doCheck = true;
  nativeCheckInputs = [ffmpeg];
  preCheck = let
    qtModules = with qt6; [qtbase qtdeclarative qtmultimedia qtsvg qtwayland];
  in ''
    export HOME=$(mktemp -d)
    export FONTCONFIG_FILE=${makeFontsConf {fontDirectories = [noto-fonts];}}
    export QT_PLUGIN_PATH=${lib.makeSearchPath qt6.qtbase.qtPluginPrefix qtModules}
    export NIXPKGS_QT6_QML_IMPORT_PATH=${lib.makeSearchPath qt6.qtbase.qtQmlPrefix qtModules}
  '';

  # Flowtunes runs ffmpeg to draw the waveform of each tune. Arch gets it from
  # depends. omarchy-models comes from omarchy-local-ai on PATH.
  qtWrapperArgs = [
    "--prefix PATH : ${lib.makeBinPath [ffmpeg]}"
  ];

  meta = {
    description = "Endless music in the genre you pick, made with Omarchy local music models";
    homepage = "https://github.com/omacom/flowtunes";
    license = lib.licenses.mit;
    mainProgram = "flowtunes";
    platforms = lib.platforms.linux;
  };
})
