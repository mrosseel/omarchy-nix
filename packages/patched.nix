{
  inputs,
  pkgs,
}:
# Hyprland, aquamarine, quickshell and greetd with the patches that Omarchy
# ships in its own builds. The patches come from omacom/omarchy-pkgs
# (pkgbuilds/<pkg>) as verbatim copies. Each list applies in the same order as
# the PKGBUILD's prepare(). To sync, overwrite the files in <pkg>-patches/.
#
# Every module gets these packages from this file. The greeter and the session
# must run the same Hyprland build. Hyprland and quickshell come from their
# flake inputs and do not use the caller's pkgs, so the NixOS and Home Manager
# modules get the same store paths.
let
  system = pkgs.stdenv.hostPlatform.system;
  withPatches = dir: names: old: {
    patches = (old.patches or []) ++ map (name: dir + "/${name}") names;
  };

  # pkgbuilds/aquamarine. Hyprland's startup hold needs aq-splash-adopt.patch.
  aquamarine = inputs.hyprland.inputs.aquamarine.packages.${system}.aquamarine.overrideAttrs (withPatches ./aquamarine-patches [
    "0001-drm-re-read-possible-CRTCs-when-rescanning-connectors.patch"
    "0004-drm-reconnect-an-output-whose-connector-gained-modes.patch"
    "aq-ctm-none-is-identity.patch"
    "aq-splash-adopt.patch"
    "aq-hdr-none-stays-none.patch"
    "drm-skip-modifiers-already-in-the-plane-format-list.patch"
  ]);

  # pkgbuilds/hyprland. Hyprland links against the patched aquamarine above.
  hyprland = (inputs.hyprland.packages.${system}.hyprland.override {inherit aquamarine;}).overrideAttrs (withPatches ./hyprland-patches [
    "nvidia-egl-teardown.patch"
    "wl-output-global-grace.patch"
    "monitor-rule-vrr.patch"
    "held-pointer-without-keyboard-focus.patch"
    "hypr-monitor-added-zoom.patch"
    "hypr-startup-hold.patch"
    "hypr-startup-cursor.patch"
    "modeless-monitor-blur-refresh.patch"
  ]);

  # pkgbuilds/quickshell. The flake's package is a wrapper that copies the
  # unwrapped build, so patch the unwrapped build and copy that one.
  quickshellFlake = inputs.quickshell.packages.${system}.default;
  quickshellUnwrapped = quickshellFlake.unwrapped.overrideAttrs (withPatches ./quickshell-patches [
    "load_qtquick_611.patch"
    "quickshell-layershell-cursor.patch"
  ]);
  quickshell = quickshellFlake.overrideAttrs (old: {
    installPhase = ''
      mkdir -p $out
      cp -r ${quickshellUnwrapped}/* $out
    '';
    passthru = old.passthru // {unwrapped = quickshellUnwrapped;};
  });

  # pkgbuilds/greetd. The patch adds the [terminal] key text_mode.
  greetd = pkgs.greetd.overrideAttrs (withPatches ./greetd-patches [
    "greetd-text-mode.patch"
  ]);
in {
  inherit aquamarine hyprland quickshell greetd;
}
