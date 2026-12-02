{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeBinaryWrapper,
  libxcb,
  ripgrep,
  fd,
}:
# Omarchy ships Pi as the upstream release binary. nixpkgs has a source build,
# but it is at 1.4.0, so this follows the PKGBUILD and installs the 1.7.0
# release. The binary is a Bun executable. Its JavaScript sits in an ELF
# section, so patchelf keeps it, but strip removes it.
let
  sources = {
    x86_64-linux = {
      arch = "x64";
      hash = "sha256-QvftZ+g/cn/lHdJ0bVDcRcfReEFZqVGClqKCQCrGj0o=";
    };
    aarch64-linux = {
      arch = "arm64";
      hash = "sha256-zSCc/JD7lPtLAMzXhajWSkoVT5JOUviP6+ts821cmiQ=";
    };
  };
  source = sources.${stdenv.hostPlatform.system} or (throw "pi-coding-agent: unsupported system ${stdenv.hostPlatform.system}");
in
  stdenv.mkDerivation (finalAttrs: {
    pname = "pi-coding-agent";
    version = "1.7.0";

    src = fetchurl {
      url = "https://github.com/earendil-works/pi/releases/download/v${finalAttrs.version}/pi-linux-${source.arch}.tar.gz";
      inherit (source) hash;
    };

    licenseFile = fetchurl {
      url = "https://raw.githubusercontent.com/earendil-works/pi/v${finalAttrs.version}/LICENSE";
      hash = "sha256-R4Cm6dSyITeEAnCSuPMF1JBZcoSV+rHduT88b7iyg8c=";
    };

    sourceRoot = "pi";

    nativeBuildInputs = [autoPatchelfHook makeBinaryWrapper];
    # The X11 clipboard module beside the binary links libxcb.
    buildInputs = [libxcb];

    dontConfigure = true;
    dontBuild = true;
    dontStrip = true;

    # Pi reads its themes, docs and native modules from beside the binary.
    installPhase = ''
      runHook preInstall

      mkdir -p $out/lib $out/bin
      cp -r . $out/lib/pi-coding-agent
      install -Dm644 ${finalAttrs.licenseFile} $out/share/licenses/pi-coding-agent/LICENSE

      runHook postInstall
    '';

    # Nix updates this install, so Pi's own check for a newer release would
    # only point at a `pi update` that cannot replace it. Pi uses ripgrep and fd
    # from PATH. The wrapper adds them after the user's PATH, so that NixOS does
    # not need the binaries that Pi downloads.
    postFixup = ''
      makeWrapper $out/lib/pi-coding-agent/pi $out/bin/pi \
        --set PI_SKIP_VERSION_CHECK 1 \
        --suffix PATH : ${lib.makeBinPath [ripgrep fd]}
    '';

    meta = {
      description = "Pi, a terminal coding agent that works with any model provider";
      homepage = "https://pi.dev";
      license = lib.licenses.mit;
      mainProgram = "pi";
      platforms = builtins.attrNames sources;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    };
  })
