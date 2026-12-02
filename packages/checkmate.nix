{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  qt6,
  xvfb-run,
}:
# Checkmate is 3D chess for one or two players, with a computer opponent.
# Users start it from the app launcher as "Chess" (checkmate.desktop runs
# `checkmate open`).
stdenv.mkDerivation (finalAttrs: {
  pname = "checkmate";
  version = "0.1.4";

  # CMakeLists.txt takes the version from the source directory name
  # (checkmate-<version>, as in the release tarball) and falls back to
  # `git describe`, then to "dev". Name the source the same way, so that
  # `checkmate --version` reports the release.
  src = fetchFromGitHub {
    name = "checkmate-${finalAttrs.version}";
    owner = "omacom";
    repo = "checkmate";
    tag = "v${finalAttrs.version}";
    hash = "sha256-90LJx6Sp5L++YpflMqTr01SGQOSEhcN0PQPtKpSQlY8=";
  };

  # bin/build runs cmake with CMAKE_BUILD_TYPE=Release and make. The cmake hook
  # does the same steps, and the PKGBUILD installs with `cmake --install`.
  # CMakeLists.txt requires xvfb-run at configure time for its test, as the
  # PKGBUILD makedepends on xorg-server-xvfb.
  nativeBuildInputs = [cmake qt6.wrapQtAppsHook xvfb-run];

  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtquick3d
    qt6.qtsvg
    qt6.qtwayland
  ];

  # The PKGBUILD check() also runs the main test suite in Xvfb with Mesa
  # software OpenGL. That needs an X server and is slow, so run only the
  # test that needs no display: `checkmate --version` must report a version.
  doCheck = true;
  checkPhase = ''
    runHook preCheck
    ctest --output-on-failure -R checkmate_version_without_display
    runHook postCheck
  '';

  meta = {
    description = "Native 3D chess with original piece sets, local multiplayer, and a computer opponent";
    homepage = "https://github.com/omacom/checkmate";
    license = lib.licenses.mit;
    mainProgram = "checkmate";
    platforms = lib.platforms.linux;
  };
})
