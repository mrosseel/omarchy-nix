{
  config,
  lib,
  ...
}: let
  cfg = config.omarchy;
  global = cfg.region == "global";
  environment = ../../default/regions + "/${cfg.region}/environment.conf";
in {
  config = lib.mkMerge [
    # The region marker that omarchy-region reads (docs/regions.md). Upstream
    # writes it only for a regional install, and a missing file means global.
    # Nix deviation: upstream writes it at install or with omarchy-region-set.
    # On NixOS the omarchy.region option sets it.
    (lib.mkIf (!global) {
      environment.etc."omarchy/region".text = "${cfg.region}\n";
    })

    # The region's session environment, as install/config/region.sh. The
    # systemd environment.d generator reads it from the next login.
    (lib.mkIf (builtins.pathExists environment) {
      environment.etc."environment.d/60-omarchy-region.conf".source = environment;
    })

    # The region's starting theme, as default/regions/<region>/theme. A theme
    # that the user sets has priority.
    (lib.mkIf (cfg.region == "cn") {
      omarchy.theme = lib.mkDefault "jade-horse";
    })

    # Nix deviation: upstream puts China replicas first in the pacman mirror
    # list and in the [omarchy] section of pacman.conf. pacman has no function
    # on NixOS. The Nix counterpart is a China mirror of cache.nixos.org, before
    # cache.nixos.org. The mirror serves the same signed paths, so it adds no
    # signing key, as upstream adds no repository or key. Nix uses the next
    # substituter when the mirror fails.
    (lib.mkIf (cfg.region == "cn") {
      nix.settings.substituters = lib.mkBefore ["https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store"];
    })
  ];
}
