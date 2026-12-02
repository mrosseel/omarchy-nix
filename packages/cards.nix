{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  qt6,
  bash,
  makeFontsConf,
  dejavu_fonts,
}:
# Cards is Klondike solitaire in four card series, one drawn in the Omarchy
# theme. Users start it from the app launcher (cards.desktop runs
# `cards open`).
stdenv.mkDerivation (finalAttrs: {
  pname = "cards";
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "cards";
    tag = "v${finalAttrs.version}";
    hash = "sha256-tOwGozKCQDBtB5Fm+BrYTIj2gPWniaPH5h898/Q0fsY=";
  };

  # bin/build runs cmake with CMAKE_BUILD_TYPE=Release and make. The cmake hook
  # does the same steps, and the PKGBUILD installs with `cmake --install`.
  nativeBuildInputs = [cmake qt6.wrapQtAppsHook];

  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtsvg
    qt6.qtwayland
  ];

  # The PKGBUILD check() runs the tests with DejaVu fonts. CMake sets the
  # offscreen platform for them. The fake engine in the tests has a /bin/bash
  # shebang, which the build sandbox does not have, so point it at the Nix
  # store. The tests run before the wrapper exists, so give them the Qt plugin
  # and QML paths and the fonts here.
  postPatch = ''
    substituteInPlace tests/cards_tests.cpp \
      --replace-fail '#!/bin/bash' '#!${lib.getExe bash}'
  '';

  doCheck = true;
  preCheck = let
    qtModules = with qt6; [qtbase qtdeclarative qtsvg qtwayland];
  in ''
    export HOME=$(mktemp -d)
    export FONTCONFIG_FILE=${makeFontsConf {fontDirectories = [dejavu_fonts];}}
    export QT_PLUGIN_PATH=${lib.makeSearchPath qt6.qtbase.qtPluginPrefix qtModules}
    export NIXPKGS_QT6_QML_IMPORT_PATH=${lib.makeSearchPath qt6.qtbase.qtQmlPrefix qtModules}
  '';

  meta = {
    description = "Klondike solitaire in four card series, one drawn in the Omarchy theme";
    homepage = "https://github.com/omacom/cards";
    license = lib.licenses.mit;
    mainProgram = "cards";
    platforms = lib.platforms.linux;
  };
})
