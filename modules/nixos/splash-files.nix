# The store copy of default/splash that the login screen (login.nix) and the
# boot splash (boot-splash.nix) share. The vendored files stay upstream copies.
# This build points their /usr paths into the store.
{
  config,
  pkgs,
  hyprlandPkg,
  quickshellPkg,
}: let
  # default/splash/layouts reads XKBLAYOUT and XKBVARIANT from vconsole.conf.
  # Nix deviation: NixOS keeps the keyboard in services.xserver.xkb, and its
  # /etc/vconsole.conf names only the console keymap, so the greeter and the
  # boot splash read the same keys from this file instead.
  xkb = config.services.xserver.xkb;
  vconsole = pkgs.writeText "omarchy-greeter-vconsole.conf" ''
    XKBLAYOUT=${xkb.layout}
    XKBVARIANT=${xkb.variant}
    XKBOPTIONS=${xkb.options}
  '';
in
  pkgs.runCommand "omarchy-splash" {passthru = {inherit vconsole;};} ''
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
  ''
