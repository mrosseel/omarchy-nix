{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:
# Omarchy 4.6 moved the theme live background loops out of the main repo
# into this package.
# The install loop follows the PKGBUILD, so the tree under $out/share/omarchy
# matches /usr/share/omarchy on Arch.
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "omarchy-themes-loops";
  version = "2026.11.30";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "omarchy-themes-loops";
    tag = "v${finalAttrs.version}";
    hash = "sha256-+yiM7bDh5kZHvI837ea1TarqB5P6cv/hyxmGoRplLYs=";
  };

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    local file theme
    for file in */*.mp4; do
      theme=''${file%%/*}
      install -Dm644 "$file" "$out/share/omarchy/themes/$theme/backgrounds/loops/''${file#*/}"
    done

    runHook postInstall
  '';

  meta = {
    description = "Live background loops for the Omarchy themes";
    homepage = "https://github.com/omacom/omarchy-themes-loops";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
})
