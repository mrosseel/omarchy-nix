{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  qt6,
}:
# Plain is the text editor for config files, and the default editor in
# quattro. plain.desktop runs `plain -- %f`.
stdenv.mkDerivation (finalAttrs: {
  pname = "plain";
  version = "0.4.2";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "plain";
    tag = "v${finalAttrs.version}";
    hash = "sha256-q6CgaS0pO2Hx7jcET9+cePSpaemlzD8c89wQekZfqno=";
    # CMakeLists.txt reads the version from the name of the source directory
    # (plain-<version>, as the release tarball unpacks). Without this name the
    # directory is "source" and `plain --version` says "dev".
    name = "plain-${finalAttrs.version}";
  };

  nativeBuildInputs = [cmake qt6.wrapQtAppsHook];
  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtwayland
  ];

  # The project has no install rules. Install the same files as the upstream
  # PKGBUILD by hand, from the CMake build directory.
  installPhase = ''
    runHook preInstall
    install -Dm755 plain $out/bin/plain
    install -Dm644 ../LICENSE $out/share/licenses/plain/LICENSE
    install -Dm644 ../pkgbuild/plain.svg $out/share/icons/hicolor/scalable/apps/plain.svg
    install -Dm644 ../pkgbuild/plain.desktop $out/share/applications/plain.desktop
    install -Dm644 ../README.md $out/share/doc/plain/README.md
    runHook postInstall
  '';

  meta = {
    description = "Omarchy's text editor for config files";
    homepage = "https://github.com/omacom/plain";
    license = lib.licenses.mit;
    mainProgram = "plain";
    platforms = lib.platforms.linux;
  };
})
