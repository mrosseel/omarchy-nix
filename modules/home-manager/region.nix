{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.omarchy;
in {
  # The region's mirror files that only a config file can set (RubyGems and
  # Bundler, Composer, Cargo), from default/regions/<region>/home.
  #
  # Nix deviation: upstream seeds them at install (install/user/region.sh) and
  # changes them with omarchy-region-set. On NixOS the omarchy.region option
  # sets the region, so each activation does the home part of
  # omarchy-region-set. It removes the files of another region while they
  # match the shipped copy. Then it copies the files of this region where no
  # file is. It never replaces a file and never writes through a symlink, so a
  # file that the user changed or links from a dotfiles repository stays.
  home.activation.seedOmarchyRegionHome = lib.hm.dag.entryAfter ["writeBoundary"] ''
    regions=${../../default/regions}
    chosen="$regions/${cfg.region}/home"
    real_home=$(${pkgs.coreutils}/bin/realpath "$HOME")
    homes=()
    for home in "$regions"/*/home; do
      if [[ -d $home && $home != "$chosen" ]]; then
        homes+=("$home")
      fi
    done
    if [[ -d $chosen ]]; then
      homes+=("$chosen")
    fi
    for home in "''${homes[@]}"; do
      while IFS= read -r -d ''' file; do
        rel=''${file#"$home"/}
        seeded="$HOME/$rel"
        if [[ $(${pkgs.coreutils}/bin/realpath -m "$seeded") != "$real_home/$rel" ]]; then
          continue
        elif [[ $home == "$chosen" ]]; then
          if [[ ! -e $seeded ]]; then
            $DRY_RUN_CMD mkdir -p "''${seeded%/*}"
            $DRY_RUN_CMD cp "$file" "$seeded"
            $DRY_RUN_CMD chmod 644 "$seeded"
          fi
        elif ${pkgs.diffutils}/bin/cmp -s "$file" "$seeded"; then
          $DRY_RUN_CMD rm "$seeded"
        fi
      done < <(${pkgs.findutils}/bin/find "$home" -type f -print0)
    done
  '';
}
