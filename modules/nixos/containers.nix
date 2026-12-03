{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.omarchy;
in {
  virtualisation.containers.enable = true;
  virtualisation = {
    docker.enable = true;
    # Upstream base packages podman and crun: omarchy-local-ai runs the local
    # models in rootless Podman. NixOS runs Podman containers with crun.
    podman.enable = true;
  };

  # The docker group is root-equivalent, so upstream leaves the user out of it
  # by default and gates daemon access behind a polkit prompt instead
  # (omarchy-sudo-docker / omarchy-launch-docker-tui). Sudoless Docker is the
  # explicit opt-in.
  users.users.${cfg.username} = lib.mkIf (config.virtualisation.docker.enable && cfg.containers.sudoless_docker) {
    extraGroups = ["docker"];
  };
}
