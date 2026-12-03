inputs: {
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.omarchy;
  patched = import ../../packages/patched.nix {inherit inputs pkgs;};
  hyprlandPkg = patched.hyprland;
  quickshellPkg = patched.quickshell;

  loginUser =
    if cfg.seamless_boot.username != null
    then cfg.seamless_boot.username
    else cfg.username;

  # default/splash/layouts reads XKBLAYOUT and XKBVARIANT from vconsole.conf.
  # Nix deviation: NixOS keeps the keyboard in services.xserver.xkb, and its
  # /etc/vconsole.conf names only the console keymap, so the greeter reads the
  # same two keys from this file instead.
  xkb = config.services.xserver.xkb;
  vconsole = pkgs.writeText "omarchy-greeter-vconsole.conf" ''
    XKBLAYOUT=${xkb.layout}
    XKBVARIANT=${xkb.variant}
    XKBOPTIONS=${xkb.options}
  '';

  # The login screen's half of default/splash: the greeter, its Hyprland
  # config, the Quickshell UI and the session it starts. The vendored files
  # stay upstream copies. This build points their /usr paths into the store.
  # The boot splash half (the initramfs hooks, sway and the shutdown handoff)
  # needs mkinitcpio and is not used here.
  splash = pkgs.runCommand "omarchy-splash" {} ''
    cp -r --no-preserve=mode ${../../default/splash} $out
    chmod +x $out/greeter $out/layouts $out/login-session
    patchShebangs $out/greeter $out/layouts $out/login-session
    substituteInPlace $out/greeter \
      --replace-fail /usr/share/omarchy/default/splash $out \
      --replace-fail /etc/vconsole.conf ${vconsole} \
      --replace-fail "Hyprland --config" "${hyprlandPkg}/bin/Hyprland --config"
    substituteInPlace $out/greeter.lua \
      --replace-fail "quickshell --path /usr/share/omarchy/default/splash" "${quickshellPkg}/bin/quickshell --path $out"
    substituteInPlace $out/ui/greeter.qml \
      --replace-fail /usr/share/omarchy/default/splash $out
    substituteInPlace $out/ui/Splash.qml \
      --replace-fail /usr/share/fonts/noto/NotoSansMono-Regular.ttf ${pkgs.noto-fonts}/share/fonts/noto/NotoSansMono.ttf
  '';

  # greetd starts its commands with a bare system PATH. The greeter needs
  # Hyprland's hyprctl, and the session needs uwsm and systemd-cat.
  withPath = name: target:
    pkgs.writeShellScript name ''
      export PATH=${lib.makeBinPath [hyprlandPkg pkgs.coreutils pkgs.gawk pkgs.getent pkgs.systemd]}:/run/current-system/sw/bin:$PATH
      exec ${target} "$@"
    '';
  greeter = withPath "omarchy-greeter" "${splash}/greeter";
  loginSession = withPath "omarchy-login-session" "${splash}/login-session";

  # The login screen's colors and the themed shutdown icon, written by
  # omarchy-theme-set-splash-colors on every theme change. This copy runs as
  # root through the sudoers rule below, so it is a store path, not the user's
  # $OMARCHY_PATH copy.
  splashColors = pkgs.runCommand "omarchy-theme-set-splash-colors" {} ''
    mkdir -p $out/bin
    cp ${../../bin/omarchy-theme-set-splash-colors} $out/bin/omarchy-theme-set-splash-colors
    cp ${../../bin/omarchy-theme-set-splash-icon} $out/bin/omarchy-theme-set-splash-icon
    chmod +x $out/bin/*
  '';
  hexArg = "[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]";
in {
  # Omarchy 4.6 replaced SDDM with greetd running Omarchy's own login screen
  # (install/login/greetd.sh and bin/omarchy-system-login). The login screen
  # is Hyprland running the Quickshell greeter for one user, and autologin is
  # greetd's initial_session.
  services.greetd = {
    enable = true;
    package = patched.greetd;
    settings = {
      # bin/omarchy-system-login: greetd leaves the VT in the graphics mode
      # that the boot splash set. The patched greetd reads this key.
      terminal.text_mode = false;
      general.service = "omarchy-login";
      default_session = {
        command = "${greeter} ${loginUser}";
        user = "greeter";
      };
      initial_session = lib.mkIf cfg.seamless_boot.enable {
        command = "${loginSession}";
        user = loginUser;
      };
    };
  };

  # etc/pam.d/omarchy-login: the sessions greetd starts get greetd's stack
  # after pam_env sets the session type and desktop that pam_systemd records.
  security.pam.services.omarchy-login.text = ''
    auth      include   greetd
    account   include   greetd
    session   required  ${pkgs.linux-pam}/lib/security/pam_env.so conffile=${splash}/login-session.env readenv=0
    session   include   greetd
  '';

  # Upstream strips the gnome-keyring lines from the login stack, so no
  # encrypted login keyring conflicts with the passwordless default keyring.
  security.pam.services.greetd.enableGnomeKeyring = false;

  # etc/systemd/system/greetd.service.d/10-omarchy-wait-drm.conf: wait for the
  # GPU's own DRM driver to replace simpledrm before Hyprland starts on it.
  systemd.services.greetd.serviceConfig.ExecStartPre = [
    "-${pkgs.bash}/bin/bash ${../../bin/omarchy-system-wait-drm}"
  ];

  environment.systemPackages = [splashColors];
  systemd.tmpfiles.rules = ["d /var/lib/omarchy/login 0755 root root -"];

  # etc/sudoers.d/omarchy-theme-splash: a theme change writes the login
  # screen's colors without a password, for four colors and nothing else.
  security.sudo.extraConfig = ''
    %wheel ALL=(root) NOPASSWD: /run/current-system/sw/bin/omarchy-theme-set-splash-colors ${hexArg} ${hexArg} ${hexArg} ${hexArg}
  '';
}
