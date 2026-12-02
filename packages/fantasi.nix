{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  qt6,
  ffmpeg,
  bash,
  coreutils,
  makeFontsConf,
  noto-fonts,
}:
# Fantasi makes images, videos and songs with the local models that
# omarchy-local-ai runs. Users start it from the app launcher (fantasi.desktop
# runs `fantasi %f`).
stdenv.mkDerivation (finalAttrs: {
  pname = "fantasi";
  version = "0.3.4";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "fantasi";
    tag = "v${finalAttrs.version}";
    hash = "sha256-iF5Or+Ug8D0sEVa8H39ebgMyuMN5J8t6Apnhw0A1Gnk=";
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
  # fonts and ffmpeg. The tests write fake engines with a /bin/bash shebang
  # and pass /bin/true and /bin/false as commands. The build sandbox has none
  # of them, so point the tests at the Nix store. The tests run before the
  # wrapper exists, so give them the Qt plugin and QML paths and the fonts.
  #
  # aFirstRunOffersWhatFitsAndLastsUntilTheFirstPrompt reads the fake engine's
  # log as soon as the file exists. The detached `refresh` call writes it
  # first, so the test fails every time in the sandbox before `use` arrives.
  # Skip that one test.
  postPatch = ''
    substituteInPlace tests/fantasi_tests.cpp \
      --replace-fail '#!/bin/bash' '#!${lib.getExe bash}' \
      --replace-fail '"/bin/true"' '"${coreutils}/bin/true"' \
      --replace-fail '"/bin/false"' '"${coreutils}/bin/false"' \
      --replace-fail 'void aFirstRunOffersWhatFitsAndLastsUntilTheFirstPrompt() {' \
        'void aFirstRunOffersWhatFitsAndLastsUntilTheFirstPrompt() { QSKIP("reads the engine log before the call arrives");'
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

  # Fantasi runs ffmpeg to take video poster frames and song waveforms. Arch
  # gets it from depends. xdg-desktop-portal (the save dialog) is a system
  # service, and omarchy-models comes from omarchy-local-ai on PATH.
  qtWrapperArgs = [
    "--prefix PATH : ${lib.makeBinPath [ffmpeg]}"
  ];

  meta = {
    description = "Make and change images with Omarchy local image models";
    homepage = "https://github.com/omacom/fantasi";
    license = lib.licenses.mit;
    mainProgram = "fantasi";
    platforms = lib.platforms.linux;
  };
})
