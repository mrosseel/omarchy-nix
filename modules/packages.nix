{
  pkgs,
  config,
  lib,
}: let
  plymouth-theme-omarchy = pkgs.callPackage ../packages/plymouth-theme-omarchy.nix {};
  hyprland-preview-share-picker = pkgs.callPackage ../packages/hyprland-preview-share-picker.nix {};
  voxtype = pkgs.callPackage ../packages/voxtype.nix {};
  ttfx = pkgs.callPackage ../packages/ttfx.nix {};
  omacalc = pkgs.callPackage ../packages/omacalc.nix {};
  omasnap = pkgs.callPackage ../packages/omasnap.nix {
    layer-shell-qt = pkgs.kdePackages.layer-shell-qt;
  };
  owe = pkgs.callPackage ../packages/owe.nix {};
  omarchy-screensaver = pkgs.callPackage ../packages/omarchy-screensaver.nix {};
  omarchy-local-ai = pkgs.callPackage ../packages/omarchy-local-ai.nix {};
  hype = pkgs.callPackage ../packages/hype.nix {};
  gliff = pkgs.callPackage ../packages/gliff.nix {};
  signed = pkgs.callPackage ../packages/signed.nix {};
  disktree = pkgs.callPackage ../packages/disktree.nix {};
  monologue = pkgs.callPackage ../packages/monologue.nix {};
  superwhisper = pkgs.callPackage ../packages/superwhisper.nix {};
  folio = pkgs.callPackage ../packages/folio.nix {};
  omaview = pkgs.callPackage ../packages/omaview.nix {};
  plain = pkgs.callPackage ../packages/plain.nix {};
  omawrite = pkgs.callPackage ../packages/omawrite.nix {};
  omacut = pkgs.callPackage ../packages/omacut.nix {};
  omarchy-app-icons = pkgs.callPackage ../packages/omarchy-app-icons.nix {};
  fantasi = pkgs.callPackage ../packages/fantasi.nix {};
  flowtunes = pkgs.callPackage ../packages/flowtunes.nix {};
  # The browser reads Omarchy's flags file, as on Arch (packages/browser-with-flags.nix).
  withFlags = package: exes: flagsFile: pkgs.callPackage ../packages/browser-with-flags.nix {inherit package exes flagsFile;};
  browser =
    if cfg.browser == "brave"
    then withFlags pkgs.brave ["brave"] "brave-flags.conf"
    else if cfg.browser == "chrome"
    then withFlags pkgs.google-chrome ["google-chrome" "google-chrome-stable"] "chrome-flags.conf"
    else withFlags pkgs.chromium ["chromium" "chromium-browser"] "chromium-flags.conf";
  cards = pkgs.callPackage ../packages/cards.nix {};
  checkmate = pkgs.callPackage ../packages/checkmate.nix {};
  pi-coding-agent = pkgs.callPackage ../packages/pi-coding-agent.nix {};
  playwright-cli = pkgs.callPackage ../packages/playwright-cli.nix {};
  # fcitx5 with the addons upstream installs for Japanese, Korean and Chinese
  # (install/omarchy-base.packages). omarchy-fcitx5.service runs this build.
  fcitx5 = pkgs.qt6Packages.fcitx5-with-addons.override {
    addons = with pkgs;
      [
        fcitx5-gtk
        qt6Packages.fcitx5-qt
        fcitx5-chewing
        qt6Packages.fcitx5-chinese-addons
        fcitx5-hangul
        fcitx5-mozc
        fcitx5-table-extra
      ]
      # Superwhisper types the dictated text through its own fcitx5 addon.
      ++ lib.optionals cfg.superwhisper.enable [superwhisper];
  };
  cfg = config.omarchy;
in {
  inherit fcitx5;

  # Regular packages
  systemPackages = with pkgs;
    [
      # Base system tools
      git
      vim
      # quattro added the original `vi` to the base packages. On Arch the `vi`
      # package owns /usr/bin/{vi,ex,view} and vim owns none of them, so nvi
      # takes priority here to land the same three commands.
      (lib.hiPrio nvi)
      libnotify
      pavucontrol
      brightnessctl
      ffmpeg
      hyprshot
      hyprpicker
      hyprsunset
      alejandra
      pamixer
      playerctl
      bibata-cursors
      gnome-themes-extra
      blueman
      xdg-utils
      xdg-terminal-exec
      # Upstream base packages that the shell and bin/ scripts call.
      wl-clipboard # clipboard plugin (wl-paste --watch), notifications
      socat # omarchy-shell IPC, omarchy-hyprland-monitor-watch
      grim # omarchy-capture-qr, omarchy-capture-text
      (tesseract.override {enableLanguages = ["eng"];}) # omarchy-capture-text
      cliamp # Music TUI binding
      pulseaudio # pactl only, for the omarchy-audio-* scripts; PipeWire stays the server
      desktop-file-utils # update-desktop-database for webapp-remove
      e2fsprogs # chattr for disk-speedtest and hibernation-setup
      v4l-utils # v4l2-ctl for the screen recording webcam overlay
      ghostscript # driverless printers print again (4.6)
      pciutils # lspci for the omarchy-hw-* probes; Arch has it in the base system
      iw # omarchy-network-band and omarchy-network-wifi
      xorg.xrandr # 4.6 base package
      adwaita-icon-theme # Adwaita icons and cursors; 4.6 dropped Yaru for them
      omarchy-app-icons # applications/icons in hicolor, as omarchy-settings installs them

      # Terminal emulators
      ghostty
      alacritty
      kitty
      foot

      # Screenshot and recording
      omasnap # Custom package; replaced tensaku upstream (quattro)
      wf-recorder
      gpu-screen-recorder
      slurp
      hyprland-preview-share-picker # Custom package

      # Audio management
      wiremix

      # Omarchy 4 desktop shell deps (bar/launcher/menu/notifications/osd/lock/
      # polkit/background all live in omarchy-shell; quickshell itself is added by
      # modules/home-manager/omarchy-shell.nix).
      glib # gsettings, used by omarchy-theme-set-gnome for the GTK light/dark theme
      imagemagick # thumbnails for omarchy-menu-images (theme/background pickers), transcode, bar-text-color
      fcitx5 # input method with addons (see the let binding above)
      fcitx5-gtk
      qt6Packages.fcitx5-qt
      libsForQt5.fcitx5-qt

      # Shell tools
      fzf
      zoxide
      ripgrep
      eza
      fd
      jq
      yt-dlp # the yt-dlp browser extension downloads with it
      # The clipboard watcher's capture.sh decodes mixed UTF-16 clipboard text
      # with perl (Encode + JSON::PP, both core). Arch always has perl; here it
      # has to be asked for, or every clipboard entry is dropped.
      perl
      curl
      unzip
      wget
      gnumake
      cmake # Omarchy apps build with CMake (omarchy-make-app)
      nodejs # 4.6 base package, for agent CLIs and Game Vibes Studio
      uv # 4.6 base package
      # The python scripts in bin/ (omarchy-file-select, omarchy-agent-usage-*,
      # omarchy-dev-font) run `#!/usr/bin/env python3`. Arch's python-gobject is
      # a system package there; here the interpreter on PATH has to carry it.
      (python3.withPackages (ps: [ps.pygobject3]))
      ddcutil # omarchy-brightness-display-ddc, external monitor brightness
      vips # omarchy-menu-images thumbnails (upstream libvips)
      qrencode # omarchy-network-qr, the Wi-Fi share card
      zbar # omarchy-capture-qr decodes what the region picker grabs
      libqalculate # qalc, behind the menu's inline calculator
      # Terminal multiplexer alongside tmux (quattro ships both)
      herdr

      # TUIs
      lazygit
      # install/hardware/amd/rocm.sh: btop reads AMD cards through rocm-smi.
      (
        if cfg.hardware.amd_gpu.enable
        then btop-rocm
        else btop
      )
      powertop
      fastfetch
      gum
      bluetui
      inxi

      # Native Wayland screensaver (quattro replaced the terminal one). It
      # draws the branding text with ttfx effects.
      omarchy-screensaver
      ttfx

      # The engine behind `omarchy agent local`
      omarchy-local-ai

      # GUIs
      browser
      obsidian
      vlc
      folio # Files: 4.6 replaced Nautilus with Folio
      omaview # 4.6 replaced imv and mpv with Omaview
      plain # 4.6 default editor
      omawrite # Markdown files open in Omawrite
      omacut # video editor
      fantasi # image, video and music models (4.6 default app)
      flowtunes # music (4.6 default app)
      cards # 4.6 default game
      checkmate # 4.6 default game (Chess)
      omacalc # quattro replaced gnome-calculator with omacalc
      loupe
      krita
      pinta
      localsend
      signed # quattro replaced Xournal++ with Signed for signing PDFs
      disktree # quattro replaced the dua Disk Usage TUI with Disktree
      hype # Markdown presentations
      monologue # webcam recorder
      gliff # Hyprland remote desktop over SSH
    ]
    ++ lib.optionals cfg.office_suite.enable [
      libreoffice-fresh
    ]
    ++ lib.optionals cfg.voxtype.enable [
      voxtype
      wtype
    ]
    ++ lib.optionals cfg.superwhisper.enable [
      superwhisper
    ]
    ++ [
      # Can't find this in nixpkgs!
      # Might have to make it ourselves
      # asdcontrol

      signal-desktop

      # Commercial GUIs
      typora
      dropbox
      spotify
      # zoom

      # Development tools
      github-desktop
      gh
      pi-coding-agent # Pi: 4.6 ships it as a package and opens local models in it
      playwright-cli # the agents' look tools screenshot pages with it

      # Containers
      docker-compose
      docker-buildx

      # Database client libraries (needed by dev tools to connect to MySQL/PostgreSQL)
      mariadb.client
      postgresql.lib

      # Thumbnails in Files
      ffmpegthumbnailer

      # Credential storage
      gnome-keyring
      libsecret

      # Qt Wayland and theming
      kdePackages.qtwayland
      qt5.qtwayland
      qtengine # QT_QPA_PLATFORMTHEME=qtengine in default/hypr/envs.lua
    ];

  homePackages = with pkgs; [
  ];

  # Plymouth theme
  plymouthThemes = [
    plymouth-theme-omarchy
  ];
}
