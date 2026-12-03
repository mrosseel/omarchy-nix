{
  config,
  lib,
  pkgs,
  ...
}: let
  flags = file:
    lib.replaceStrings ["/usr/share/omarchy/"] ["${config.home.homeDirectory}/.local/share/omarchy/"]
    (builtins.readFile file);
in {
  # Chromium browser configuration

  home.file.".local/share/omarchy/default/chromium/extensions/copy-url" = {
    source = ../../default/chromium/extensions/copy-url;
    recursive = true;
  };

  # Downloads the page's video with yt-dlp through a native messaging host.
  home.file.".local/share/omarchy/default/chromium/extensions/yt-dlp" = {
    source = ../../default/chromium/extensions/yt-dlp;
    recursive = true;
  };
  home.file.".local/share/omarchy/default/chromium/native-messaging-hosts/com.omarchy.ytdlp.json".source =
    ../../default/chromium/native-messaging-hosts/com.omarchy.ytdlp.json;

  # Slims WhatsApp Web's chrome down and follows the system light/dark mode.
  home.file.".local/share/omarchy/default/chromium/extensions/whatsapp-slim" = {
    source = ../../default/chromium/extensions/whatsapp-slim;
    recursive = true;
  };

  # Copy URL now hands the URL to a native messaging host, which owns the
  # Wayland clipboard write and the confirmation toast (the old in-page
  # clipboard write only worked on focused, non-restricted pages).
  home.file.".local/share/omarchy/default/chromium/native-messaging-hosts/com.omarchy.copy_url.json".source =
    ../../default/chromium/native-messaging-hosts/com.omarchy.copy_url.json;

  # Upstream registers the host from the installer/migration. The manifest has
  # to name an absolute path per browser profile dir, so run the same script on
  # activation instead of writing each NativeMessagingHosts file declaratively.
  home.activation.registerChromiumCopyUrlHost = lib.hm.dag.entryAfter ["writeBoundary"] ''
    OMARCHY_PATH="$HOME/.local/share/omarchy" \
      $DRY_RUN_CMD "$HOME/.local/share/omarchy/bin/omarchy-install-chromium-copy-url" || true
  '';
  home.activation.registerChromiumYtdlpHost = lib.hm.dag.entryAfter ["writeBoundary"] ''
    OMARCHY_PATH="$HOME/.local/share/omarchy" \
      $DRY_RUN_CMD "$HOME/.local/share/omarchy/bin/omarchy-install-chromium-ytdlp" || true
  '';

  # Upstream config/chromium-flags.conf and config/chrome-flags.conf, which the
  # browser wrapper reads (packages/browser-with-flags.nix). The extensions are
  # in $OMARCHY_PATH, not /usr/share/omarchy.
  xdg.configFile."chromium-flags.conf".text = flags ../../config/chromium-flags.conf;
  xdg.configFile."chrome-flags.conf".text = flags ../../config/chrome-flags.conf;

  # bin/omarchy-install-browser seed_system_title_bar: a new Chrome or Brave
  # profile starts on the system title bar, which gives it Omarchy's titlebar
  # when it floats. A profile that exists keeps its own Preferences.
  home.activation.seedBrowserSystemTitleBar = lib.hm.dag.entryAfter ["writeBoundary"] (
    lib.concatMapStrings (profile: ''
      prefs="${config.xdg.configHome}/${profile}/Default/Preferences"
      if [ ! -e "$prefs" ]; then
        run mkdir -p "$(dirname "$prefs")"
        run ${pkgs.coreutils}/bin/tee "$prefs" <<<'{"browser":{"custom_chrome_frame":false}}' >/dev/null
      fi
    '') (lib.optional (config.omarchy.browser == "chrome") "google-chrome"
      ++ lib.optional (config.omarchy.browser == "brave") "BraveSoftware/Brave-Browser")
  );

  # Chromium preferences for dark mode. Chromium writes Preferences itself, so
  # a managed file (a read-only symlink) loses all other settings and makes the
  # next activation fail on the old .backup copy. Merge the keys in instead.
  home.activation.chromiumDarkModePreferences = let
    darkMode = builtins.toJSON {
      extensions = {
        theme = {
          id = "";
          use_system = false;
          use_custom = false;
        };
      };
      browser = {
        theme = {
          color_scheme = 2; # Dark mode
          user_color = 2;
        };
      };
    };
  in
    lib.hm.dag.entryAfter ["writeBoundary"] ''
      prefs="${config.xdg.configHome}/chromium/Default/Preferences"
      if [ -L "$prefs" ]; then
        run rm "$prefs"
      fi
      run mkdir -p "$(dirname "$prefs")"
      if [ -s "$prefs" ]; then
        merged="$(${pkgs.jq}/bin/jq -c --argjson dark '${darkMode}' '. * $dark' "$prefs")" \
          && run ${pkgs.coreutils}/bin/tee "$prefs" <<<"$merged" >/dev/null
      else
        run ${pkgs.coreutils}/bin/tee "$prefs" <<<'${darkMode}' >/dev/null
      fi
    '';
}
