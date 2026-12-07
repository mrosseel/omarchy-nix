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

  # The boot splash reads its colors from the ESP (boot-splash.nix).
  bootSplash = cfg.seamless_boot.enable && cfg.seamless_boot.splash == "omarchy";

  loginUser =
    if cfg.seamless_boot.username != null
    then cfg.seamless_boot.username
    else cfg.username;

  # The login screen's half of default/splash: the greeter, its Hyprland
  # config, the Quickshell UI and the session it starts. boot-splash.nix uses
  # the same store copy for the boot splash half.
  splash = import ./splash-files.nix {inherit config pkgs hyprlandPkg quickshellPkg;};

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
    ${lib.optionalString bootSplash ''
      substituteInPlace $out/bin/omarchy-theme-set-splash-colors \
        --replace-fail 'NIX_ESP=""' 'NIX_ESP=${config.boot.loader.efi.efiSysMountPoint}'
    ''}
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
  # pam_gnome_keyring unlocks an existing login.keyring on a password login,
  # and starts gnome-keyring-daemon when the session opens. The guard skips it
  # when there is no login.keyring, so a passwordless Default_keyring install
  # never gets one. ignore=ignore keeps autologin working: it calls
  # pam_setcred without pam_authenticate.
  # Nix deviation: the guard's PATH is the system profile, not /usr/bin.
  security.pam.services.omarchy-login.text = ''
    auth      include   greetd
    auth      [success=ignore ignore=ignore default=1]  ${pkgs.linux-pam}/lib/security/pam_exec.so quiet quiet_log /bin/sh -c [PATH=/run/current-system/sw/bin; test -n "$PAM_USER" && home=$(getent passwd "$PAM_USER" | cut -d: -f6) && test -n "$home" && test -f "$home/.local/share/keyrings/login.keyring"]
    -auth     optional  ${pkgs.gnome-keyring}/lib/security/pam_gnome_keyring.so
    account   include   greetd
    session   required  ${pkgs.linux-pam}/lib/security/pam_env.so conffile=${splash}/login-session.env readenv=0
    session   include   greetd
    -session  optional  ${pkgs.gnome-keyring}/lib/security/pam_gnome_keyring.so auto_start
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
