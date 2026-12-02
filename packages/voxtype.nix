{
  lib,
  stdenv,
  fetchurl,
  fetchFromGitHub,
  autoPatchelfHook,
  makeWrapper,
  alsa-lib,
  vulkan-loader,
  wtype,
  wl-clipboard,
  curl,
}: let
  version = "1.3.2";

  # 0.7.x replaced the legacy ROCm execution provider with MIGraphX
  # (voxtype-onnx-rocm -> voxtype-onnx-migraphx). MIGraphX needs ROCm 7.x, but
  # nixpkgs is on 6.3.x, so onnx-migraphx would silently fall back to CPU here —
  # as did the old onnx-rocm on RX 7000-class GPUs. The Vulkan build accelerates
  # on AMD via Mesa/RADV with no ROCm dependency, so ship Vulkan as the main
  # binary with an avx2 CPU fallback. (Revisit migraphx once nixpkgs ships ROCm 7.x.)
  #
  # Since 1.2.0 every binary runs .gguf models in a separate process,
  # voxtype-gguf-worker. Each variant has its own worker. The baseline
  # (x86-64-v2) worker is the generic one.
  release = name: hash:
    fetchurl {
      url = "https://github.com/peteonrails/voxtype/releases/download/v${version}/voxtype-${version}-linux-x86_64-${name}";
      inherit hash;
    };

  binaries = {
    vulkan = release "vulkan" "sha256-r4NibXP5iz4jkzlU0AdqJ+OUlVnz1+AmcwD5vCuPiDw=";
    vulkanWorker = release "vulkan.gguf-worker" "sha256-jZtuDJMK7v5WxU4OzdOiP1zHOHUdS2c2S22ttNphpzY=";
    avx2 = release "avx2" "sha256-XwbUI2wB9DaT23tKfjgnZ32G2Zm4CAodJCdogzXmcCw=";
    avx2Worker = release "avx2.gguf-worker" "sha256-FfyyIfDcUXt7+jaVY5Gxp7bBHdZ8xGRdU8IQoWcIMTE=";
    genericWorker = release "baseline.gguf-worker" "sha256-Rpiq3eJGrAzZLmi4RRgAjI5rDVtmXelgyD5G4hnhV7c=";
  };

  # The source tree holds the Omarchy Settings plugin (new in 1.2.1), which the
  # PKGBUILD stages from the release source archive.
  source = fetchFromGitHub {
    owner = "peteonrails";
    repo = "voxtype";
    tag = "v${version}";
    hash = "sha256-PtnVXhyOqUb11bmpwGBY9l5e3fDbkPQfDr7/lHaplZ0=";
  };
in
  stdenv.mkDerivation {
    pname = "voxtype";
    inherit version;

    dontUnpack = true;

    nativeBuildInputs = [
      autoPatchelfHook
      makeWrapper
    ];

    buildInputs = [
      alsa-lib
      vulkan-loader
      stdenv.cc.cc.lib
    ];

    installPhase = ''
      runHook preInstall

      mkdir -p $out/bin $out/lib/voxtype

      # voxtype resolves its variant binaries from lib/voxtype (the nixos module
      # symlinks /usr/lib/voxtype -> here) and the daemon service runs
      # `lib/voxtype/voxtype-vulkan daemon`, so the variants MUST live there.
      install -Dm755 ${binaries.vulkan} $out/lib/voxtype/voxtype-vulkan
      install -Dm755 ${binaries.avx2} $out/lib/voxtype/voxtype-avx2

      # The workers go beside the variants with the PKGBUILD names.
      install -Dm755 ${binaries.genericWorker} $out/lib/voxtype/voxtype-gguf-worker
      install -Dm755 ${binaries.vulkanWorker} $out/lib/voxtype/voxtype-gguf-worker-vulkan
      install -Dm755 ${binaries.avx2Worker} $out/lib/voxtype/voxtype-gguf-worker-avx2

      # The Omarchy Settings plugin, staged by the same script as the PKGBUILD.
      # Its version must match the binaries.
      bash ${source}/scripts/stage-omarchy-plugin.sh \
        ${source}/omarchy-plugin $out/share/voxtype/omarchy-plugin
      plugin=$out/share/voxtype/omarchy-plugin/io.voxtype.settings
      [[ -f $plugin/${version}/Panel.qml ]]
      grep -q '"version"[[:space:]]*:[[:space:]]*"${version}"' $plugin/manifest.json

      # voxtype finds a variant's worker by the name of its own executable.
      # wrapProgram renames the binary to .voxtype-<variant>-wrapped, so name the
      # worker in the wrapper. The plugin is looked up in /usr/share/voxtype
      # unless VOXTYPE_OMARCHY_PLUGIN_DIR names it. The daemon links it into
      # ~/.config/omarchy/plugins when it starts.
      #
      # Wrap the Vulkan variant. XDG_DATA_DIRS -> /run/opengl-driver/share so the
      # Vulkan loader finds the RADV ICD; GGML_VK_VISIBLE_DEVICES pins the GPU.
      # Model downloads run curl, which the PKGBUILD depends on.
      wrapProgram $out/lib/voxtype/voxtype-vulkan \
        --prefix PATH : ${lib.makeBinPath [wtype wl-clipboard]} \
        --suffix PATH : ${lib.makeBinPath [curl]} \
        --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [vulkan-loader]} \
        --prefix XDG_DATA_DIRS : /run/opengl-driver/share \
        --set GGML_VK_VISIBLE_DEVICES 0 \
        --set-default VOXTYPE_GGUF_WORKER $out/lib/voxtype/voxtype-gguf-worker-vulkan \
        --set-default VOXTYPE_OMARCHY_PLUGIN_DIR $plugin

      # Wrap the avx2 CPU fallback variant.
      wrapProgram $out/lib/voxtype/voxtype-avx2 \
        --prefix PATH : ${lib.makeBinPath [wtype wl-clipboard]} \
        --suffix PATH : ${lib.makeBinPath [curl]} \
        --set-default VOXTYPE_GGUF_WORKER $out/lib/voxtype/voxtype-gguf-worker-avx2 \
        --set-default VOXTYPE_OMARCHY_PLUGIN_DIR $plugin

      # Main CLI entry point = the Vulkan build.
      ln -s $out/lib/voxtype/voxtype-vulkan $out/bin/voxtype

      runHook postInstall
    '';

    meta = with lib; {
      description = "Local voice dictation using Whisper/Parakeet AI";
      homepage = "https://github.com/peteonrails/voxtype";
      license = licenses.mit;
      platforms = ["x86_64-linux"];
      maintainers = [];
    };
  }
