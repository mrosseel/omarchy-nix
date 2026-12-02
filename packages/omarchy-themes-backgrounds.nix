{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:
# Omarchy 4.6 moved the theme background stills out of the main repo
# into this package.
# The install loop follows the PKGBUILD, so the tree under $out/share/omarchy
# matches /usr/share/omarchy on Arch.
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "omarchy-themes-backgrounds";
  version = "2026.12.01";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "omarchy-themes-backgrounds";
    tag = "v${finalAttrs.version}";
    hash = "sha256-L21F5bg6/A1Fjy1yEtdoakQRO3EXQ7zpgr0lPMR8LNg=";
  };

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    local file theme
    for file in */*; do
      theme=''${file%%/*}
      install -Dm644 "$file" "$out/share/omarchy/themes/$theme/backgrounds/''${file#*/}"
    done
    install -Dm644 LICENSE "$out/share/licenses/omarchy-themes-backgrounds/LICENSE"

    runHook postInstall
  '';

  meta = {
    description = "Background stills for the Omarchy themes";
    homepage = "https://github.com/omacom/omarchy-themes-backgrounds";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
})
