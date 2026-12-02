{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  pkg-config,
  makeWrapper,
  wayland-scanner,
  wayland-protocols,
  wayland,
  libdeflate,
  qt6,
  layer-shell-qt,
  tesseract,
  wl-clipboard,
  xdg-utils,
}:
# quattro replaced tensaku with omasnap: the screenshot overlay, annotation
# editor and OCR path behind omarchy-capture-screenshot and omarchy-clipboard-open.
stdenv.mkDerivation (finalAttrs: {
  pname = "omasnap";
  version = "1.26.3";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "omasnap";
    tag = "v${finalAttrs.version}";
    hash = "sha256-TIWdeuhUazciLUf2Nd9iEafyarM1cp7MlKHnflq6FUg=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    makeWrapper
    wayland-scanner
    qt6.wrapQtAppsHook
  ];

  buildInputs = [
    wayland
    libdeflate
    qt6.qtbase
    layer-shell-qt
  ];

  # CMakeLists.txt names the staging protocols by their Arch absolute paths.
  postPatch = ''
    substituteInPlace CMakeLists.txt \
      --replace-fail /usr/share/wayland-protocols/ \
        ${wayland-protocols}/share/wayland-protocols/
  '';

  # CMakeLists.txt takes the version from git or from an omasnap-<version>
  # source directory. The Nix source has neither, so pass it.
  cmakeFlags = [(lib.cmakeFeature "OMASNAP_VERSION" finalAttrs.version)];

  # Text extraction shells out to tesseract and the clipboard write to wl-copy;
  # neither is a runtime dependency Nix would otherwise retain. "Open" runs
  # xdg-open, which the PKGBUILD lists too. It goes after the user's PATH.
  postFixup = ''
    wrapProgram $out/bin/omasnap \
      --prefix PATH : ${lib.makeBinPath [tesseract wl-clipboard]} \
      --suffix PATH : ${lib.makeBinPath [xdg-utils]}
  '';

  postInstall = ''
    install -Dm644 ../README.md $out/share/doc/omasnap/README.md
    install -Dm644 ../LICENSE $out/share/licenses/omasnap/LICENSE
  '';

  meta = {
    description = "Native Wayland screenshot and annotation editor for Omarchy and Hyprland";
    homepage = "https://github.com/omacom/omasnap";
    license = [lib.licenses.mit lib.licenses.ofl];
    mainProgram = "omasnap";
    platforms = lib.platforms.linux;
  };
})
