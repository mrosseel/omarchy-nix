{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.omarchy;
  browserDesktop =
    if cfg.browser == "brave"
    then "brave-browser.desktop"
    else if cfg.browser == "chrome"
    then "google-chrome.desktop"
    else "chromium-browser.desktop";

  # The launchers default/regions/<region>/applications gives a new install,
  # as omarchy-refresh-applications copies them. The port never installed web
  # apps by default, so the list drops each launcher that starts a web app
  # (omarchy-launch-webapp, omarchy-webapp-handler-*). foot.desktop comes from
  # modules/home-manager/foot.nix.
  desktopFile = name: ../../applications + "/${name}.desktop";
  webApp = name:
    lib.any (line: lib.hasPrefix "Exec=omarchy-launch-webapp " line || lib.hasPrefix "Exec=omarchy-webapp-handler-" line)
    (lib.splitString "\n" (builtins.readFile (desktopFile name)));
  launchers =
    lib.filter (name: name != "" && !(lib.hasPrefix "#" name) && name != "foot" && !(webApp name))
    (lib.splitString "\n" (builtins.readFile (../../default/regions + "/${cfg.region}/applications")));
in {
  # omarchy-refresh-applications copies these from $OMARCHY_PATH/applications.
  home.file = lib.listToAttrs (map (name: {
      name = ".local/share/applications/${name}.desktop";
      value.source = desktopFile name;
    })
    launchers);

  xdg.desktopEntries = {
    # Obsidian with upstream's config/obsidian/user-flags.conf flags. On Arch
    # the package wrapper reads that file; the nixpkgs package does not, so
    # carry the flags on the desktop entry instead (same approach as Typora).
    obsidian = {
      name = "Obsidian";
      comment = "Knowledge base";
      exec = "obsidian -disable-gpu --enable-wayland-ime %u";
      icon = "obsidian";
      type = "Application";
      categories = ["Office"];
      mimeType = ["x-scheme-handler/obsidian"];
      settings.StartupWMClass = "md.Obsidian";
    };

    # Typora - Markdown editor with Wayland IME support
    typora = {
      name = "Typora";
      genericName = "Markdown Editor";
      exec = "typora --enable-wayland-ime %U";
      icon = "typora";
      type = "Application";
      categories = ["Office" "WordProcessor"];
      mimeType = ["text/markdown" "text/x-markdown"];
    };
  };

  # Default MIME type associations, as upstream default/applications/mimeapps.list.
  # The browser follows omarchy.browser. Upstream sends mailto to the HEY web
  # app, which the port does not install.
  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "inode/directory" = "folio.desktop";

      "image/png" = "omaview.desktop";
      "image/jpeg" = "omaview.desktop";
      "image/gif" = "omaview.desktop";
      "image/webp" = "omaview.desktop";
      "image/bmp" = "omaview.desktop";
      "image/tiff" = "omaview.desktop";
      "image/svg+xml" = "omaview.desktop";
      "image/x-icon" = "omaview.desktop";
      "image/x-tga" = "omaview.desktop";
      "image/x-portable-pixmap" = "omaview.desktop";
      "image/x-portable-graymap" = "omaview.desktop";
      "image/x-portable-bitmap" = "omaview.desktop";
      "image/x-xbitmap" = "omaview.desktop";
      "image/x-xpixmap" = "omaview.desktop";
      "image/heif" = "omaview.desktop";
      "image/heic" = "omaview.desktop";
      "image/avif" = "omaview.desktop";
      "image/jxl" = "omaview.desktop";

      "application/pdf" = "org.gnome.Papers.desktop";

      "x-scheme-handler/http" = browserDesktop;
      "x-scheme-handler/https" = browserDesktop;

      "video/mp4" = "omaview.desktop";
      "video/x-msvideo" = "omaview.desktop";
      "video/x-matroska" = "omaview.desktop";
      "video/x-flv" = "omaview.desktop";
      "video/x-ms-wmv" = "omaview.desktop";
      "video/mpeg" = "omaview.desktop";
      "video/ogg" = "omaview.desktop";
      "video/webm" = "omaview.desktop";
      "video/quicktime" = "omaview.desktop";
      "video/3gpp" = "omaview.desktop";
      "video/3gpp2" = "omaview.desktop";
      "video/x-ms-asf" = "omaview.desktop";
      "video/x-ogm+ogg" = "omaview.desktop";
      "video/x-theora+ogg" = "omaview.desktop";
      "video/mp2t" = "omaview.desktop";
      "video/x-m4v" = "omaview.desktop";
      "application/ogg" = "omaview.desktop";

      "audio/mpeg" = "omaview.desktop";
      "audio/flac" = "omaview.desktop";
      "audio/ogg" = "omaview.desktop";
      "audio/x-wav" = "omaview.desktop";
      "audio/wav" = "omaview.desktop";
      "audio/mp4" = "omaview.desktop";
      "audio/aac" = "omaview.desktop";
      "audio/opus" = "omaview.desktop";
      "audio/x-vorbis+ogg" = "omaview.desktop";
      "audio/x-matroska" = "omaview.desktop";

      "text/markdown" = "omawrite.desktop";
      "text/x-markdown" = "omawrite.desktop";

      "text/plain" = "omarchy-launch-editor.desktop";
      "text/english" = "omarchy-launch-editor.desktop";
      "text/x-makefile" = "omarchy-launch-editor.desktop";
      "text/x-c++hdr" = "omarchy-launch-editor.desktop";
      "text/x-c++src" = "omarchy-launch-editor.desktop";
      "text/x-chdr" = "omarchy-launch-editor.desktop";
      "text/x-csrc" = "omarchy-launch-editor.desktop";
      "text/x-java" = "omarchy-launch-editor.desktop";
      "text/x-moc" = "omarchy-launch-editor.desktop";
      "text/x-pascal" = "omarchy-launch-editor.desktop";
      "text/x-tcl" = "omarchy-launch-editor.desktop";
      "text/x-tex" = "omarchy-launch-editor.desktop";
      "application/x-shellscript" = "omarchy-launch-editor.desktop";
      "text/x-c" = "omarchy-launch-editor.desktop";
      "text/x-c++" = "omarchy-launch-editor.desktop";
      "application/xml" = "omarchy-launch-editor.desktop";
      "text/xml" = "omarchy-launch-editor.desktop";
      "text/x-lua" = "omarchy-launch-editor.desktop";
      "text/css" = "omarchy-launch-editor.desktop";
      "text/x-shellscript" = "omarchy-launch-editor.desktop";
      "application/json" = "omarchy-launch-editor.desktop";
      "application/toml" = "omarchy-launch-editor.desktop";
      "application/x-yaml" = "omarchy-launch-editor.desktop";
      "application/yaml" = "omarchy-launch-editor.desktop";
      "text/x-ini" = "omarchy-launch-editor.desktop";
      "application/x-desktop" = "omarchy-launch-editor.desktop";
      "text/x-systemd-unit" = "omarchy-launch-editor.desktop";
    };
  };
}
