{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  pkg-config,
  qt6,
  glib,
  fontconfig,
  wayland,
  zlib,
  libarchive,
}:
# Folio ("Files") is the file manager that replaces Nautilus in quattro. It is
# also the xdg-desktop-portal FileChooser backend named "folio" (`folio
# chooser`, started by D-Bus) and answers org.freedesktop.FileManager1.
stdenv.mkDerivation (finalAttrs: {
  pname = "folio";
  version = "0.8.1";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "folio";
    tag = "v${finalAttrs.version}";
    hash = "sha256-ZNHVi+V2qqPPdlcvTRDpHhQeN8wRDMKvU/wz6IOBVtw=";
  };

  nativeBuildInputs = [cmake pkg-config qt6.wrapQtAppsHook];
  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtimageformats
    qt6.qtmultimedia
    qt6.qtsvg
    qt6.qtwayland
    glib
    fontconfig
    wayland
    zlib
  ];

  # The PKGBUILD runs bin/build (a Release CMake build) and then
  # `cmake --install build`. The CMake hook does the same with
  # CMAKE_INSTALL_PREFIX=$out. CMakeLists.txt then writes $out/bin/folio into
  # the two D-Bus service files and $out/share/folio/plugins into the binary.
  # patchShebangs fixes the #!/bin/sh lines of the bundled plugin commands.

  # Folio runs bsdtar to list and unpack archives. Arch gets it from the
  # libarchive dependency. On Nix, put it on PATH.
  qtWrapperArgs = [
    "--prefix PATH : ${lib.makeBinPath [libarchive]}"
  ];

  meta = {
    description = "Files: Omarchy's file manager, quiet, keyboard-first and following the theme";
    homepage = "https://github.com/omacom/folio";
    license = lib.licenses.mit;
    mainProgram = "folio";
    platforms = lib.platforms.linux;
  };
})
