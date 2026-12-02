{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  qt6,
}:
# Omawrite ("Write") is the Markdown writing app that quattro ships by
# default. omawrite.desktop runs `omawrite %f`.
stdenv.mkDerivation (finalAttrs: {
  pname = "omawrite";
  version = "0.7.9";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "omawrite";
    tag = "v${finalAttrs.version}";
    hash = "sha256-7v2t5Wc4z/brg0KfgyE4t/qMykAI0QmlljMHe3+FXtA=";
  };

  nativeBuildInputs = [cmake qt6.wrapQtAppsHook];
  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtwayland
  ];

  # The project has no install rules. Install the same files as the upstream
  # PKGBUILD by hand, from the CMake build directory. The bundled fonts are
  # compiled into the binary, so only their licence is installed.
  installPhase = ''
    runHook preInstall
    install -Dm755 omawrite $out/bin/omawrite
    install -Dm644 ../LICENSE $out/share/licenses/omawrite/LICENSE
    install -Dm644 ../fonts/OFL.txt $out/share/licenses/omawrite/OFL.txt
    install -Dm644 ../pkgbuild/omawrite.svg $out/share/icons/hicolor/scalable/apps/omawrite.svg
    install -Dm644 ../pkgbuild/omawrite.desktop $out/share/applications/omawrite.desktop
    runHook postInstall
  '';

  meta = {
    description = "Dead-simple Markdown writing app built with Qt Quick";
    homepage = "https://github.com/omacom/omawrite";
    license = [lib.licenses.mit lib.licenses.ofl];
    mainProgram = "omawrite";
    platforms = lib.platforms.linux;
  };
})
