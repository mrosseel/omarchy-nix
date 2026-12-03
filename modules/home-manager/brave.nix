{
  config,
  lib,
  ...
}: {
  # Upstream bin/omarchy-install-browser gives Brave a copy of
  # config/chromium-flags.conf as ~/.config/brave-flags.conf.
  xdg.configFile."brave-flags.conf".text =
    lib.replaceStrings ["/usr/share/omarchy/"] ["${config.home.homeDirectory}/.local/share/omarchy/"]
    (builtins.readFile ../../config/chromium-flags.conf);
}
