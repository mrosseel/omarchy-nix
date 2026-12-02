{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:
# Omarchy 4.6 moved the theme background intro videos out of the main repo
# into this package.
# The install loop follows the PKGBUILD, so the tree under $out/share/omarchy
# matches /usr/share/omarchy on Arch.
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "omarchy-themes-intros";
  version = "2026.12.01";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "omarchy-themes-intros";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Na+ue3rGUqyQCrM87StagHeVChn9aeYiKuXSGoyOupc=";
  };

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    local file theme
    for file in */*.mp4; do
      theme=''${file%%/*}
      install -Dm644 "$file" "$out/share/omarchy/themes/$theme/backgrounds/intros/''${file#*/}"
    done

    runHook postInstall
  '';

  meta = {
    description = "Background intro videos for the Omarchy themes";
    homepage = "https://github.com/omacom/omarchy-themes-intros";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
})
