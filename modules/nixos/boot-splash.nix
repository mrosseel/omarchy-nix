# The Omarchy 4.6 boot splash (docs/boot-splash.md), with
# omarchy.seamless_boot.splash = "omarchy". sway draws with its pixman
# renderer on the kernel's KMS driver, and Quickshell on Qt Quick's software
# backend draws the logo, the disk unlock prompt and the progress bar. The
# splash stays up into the real root until the login screen or the desktop.
#
# Upstream builds it into a busybox initramfs with mkinitcpio
# (etc/initcpio/install/omarchy-splash and etc/initcpio/hooks/omarchy-splash).
# NixOS has only a systemd initrd, so this port is initrd config:
# - The build hook becomes boot.initrd.systemd.storePaths and contents. The
#   splash's files are at their upstream path, /usr/lib/omarchy-splash.
# - run_hook becomes omarchy-splash.service, and run_latehook becomes
#   omarchy-splash-late.service. The units the late hook writes into /run are
#   NixOS units here, which a file from the late unit turns on.
# - systemd-cryptsetup asks through systemd's password agents. A small agent
#   gives each question to the splash through upstream's plymouth stand-in.
inputs: {
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.omarchy;
  enabled = cfg.seamless_boot.enable && cfg.seamless_boot.splash == "omarchy";
  system = pkgs.stdenv.hostPlatform.system;
  hyprlandPkg = inputs.hyprland.packages.${system}.hyprland;
  quickshellPkg = inputs.quickshell.packages.${system}.default;
  splash = import ./splash-files.nix {inherit config pkgs hyprlandPkg quickshellPkg;};

  initrdSystemd = config.boot.initrd.systemd.package;
  inherit (pkgs) busybox;
  inherit (pkgs.qt6) qtbase qtdeclarative;
  qml = "${qtdeclarative}/lib/qt-6/qml";

  # The ESP, whose loader/credentials/omarchy-splash.cred holds the theme's
  # colors (start).
  esp = config.boot.loader.efi.efiSysMountPoint;
  espFs = config.fileSystems.${esp} or null;
  espDevice =
    if espFs != null && espFs.device != null
    then espFs.device
    else "";
  espType =
    if espFs != null && espFs.fsType != null
    then espFs.fsType
    else "vfat";

  # The keyboard the unlock prompt types with, which upstream's build hook
  # makes from vconsole.conf with default/splash/layouts.
  keyboard = pkgs.runCommand "omarchy-splash-vconsole.conf" {} ''
    ${splash}/layouts ${splash.vconsole} >$out
  '';

  # The image's /usr/lib/omarchy-splash: upstream's scripts and QML (but for
  # greeter.qml), and the Nix scripts in packages/boot-splash. The scripts keep
  # their #!/usr/bin/ash, which is busybox in the initrd (extraBin below).
  bootFiles = pkgs.runCommand "omarchy-boot-splash" {} ''
    mkdir -p $out/ui
    for file in answer plymouth power-button session stop ui-launch sway.conf; do
      cp ${splash}/$file $out/
    done
    for file in ${splash}/ui/*.qml; do
      [ "''${file##*/}" = greeter.qml ] || cp "$file" $out/ui/
    done
    cp ${keyboard} $out/vconsole.conf
    for file in start launch agent reply late; do
      cp ${../../packages/boot-splash}/$file $out/
    done
    ${lib.optionalString (config.environment.etc ? crypttab) ''
      cp ${config.environment.etc.crypttab.source} $out/crypttab
    ''}
    chmod -R u+w $out
    for file in answer plymouth power-button session stop ui-launch start launch agent reply late; do
      chmod 0755 $out/$file
    done

    substituteInPlace $out/start \
      --replace-fail @espDevice@ '${espDevice}' \
      --replace-fail @espType@ '${espType}'
    substituteInPlace $out/reply \
      --replace-fail @replyPassword@ ${initrdSystemd}/lib/systemd/systemd-reply-password

    # Nix deviation: systemd starts the splash in the cgroup of its unit,
    # where it stays after switch_root, not in the root cgroup or init.scope.
    substituteInPlace $out/stop \
      --replace-fail '"" | "0::/" | "0::/init.scope")' \
        '"" | "0::/" | "0::/init.scope" | "0::/system.slice/omarchy-splash.service")'

    # Nix deviation: PID 1 of a systemd initrd is systemd, not init. The
    # power button turns the machine off while PID 1 runs from the same root
    # as the splash: in the initrd, and not after switch_root.
    substituteInPlace $out/power-button \
      --replace-fail 'if [ "$(cat /proc/1/comm 2>/dev/null)" = init ]; then' \
        'if [ -e /etc/initrd-release ] && [ /proc/1/root -ef / ]; then'
  '';

  # The real root's copies of stop, hold and shutdown-handoff.
  rootFiles = pkgs.runCommand "omarchy-boot-splash-root" {} ''
    mkdir -p $out
    cp ${bootFiles}/stop $out/stop
    cp ${splash}/hold ${splash}/shutdown-handoff $out/
    chmod -R u+w $out
    chmod 0755 $out/*
    patchShebangs $out/hold $out/shutdown-handoff
    # Nix deviation: the splash's sway is in the cgroup of its unit (see stop).
    substituteInPlace $out/hold \
      --replace-fail '[[ $cgroup == "0::/" || $cgroup == "0::/init.scope" ]]' \
        '[[ $cgroup == "0::/" || $cgroup == "0::/init.scope" || $cgroup == "0::/system.slice/omarchy-splash.service" ]]'
  '';

  # The programs the scripts run by name. busybox gives the rest, as in
  # upstream's image.
  splashBin = pkgs.runCommand "omarchy-splash-bin" {} ''
    mkdir -p $out/bin
    ln -s ${pkgs.sway-unwrapped}/bin/sway $out/bin/
    ln -s ${pkgs.seatd.bin}/bin/seatd ${pkgs.seatd.bin}/bin/seatd-launch $out/bin/
    ln -s ${quickshellPkg}/bin/quickshell $out/bin/
  '';
  environment = [
    "PATH=${splashBin}/bin:${busybox}/bin:/bin:/sbin"
    # wlroots finds the pointer's arrow here (sway.conf).
    "XCURSOR_PATH=/usr/share/icons"
  ];
  # A command with the splash's PATH, for units whose own PATH lacks busybox.
  withPath = command: "${busybox}/bin/env PATH=${splashBin}/bin:${busybox}/bin:/bin:/sbin ${command}";

  # Plymouth draws only the shutdown splash (docs/boot-splash.md, "Where
  # Plymouth still runs"). Nix deviation: upstream keeps the plymouth package
  # and masks its boot splash. Here boot.plymouth stays off, so no Plymouth
  # goes into the initrd. This is the part of the NixOS Plymouth module that
  # the shutdown units need: the package, the config and the theme.
  plymouth = pkgs.plymouth.override {systemd = config.boot.initrd.systemd.package;};
  plymouthThemes = pkgs.buildEnv {
    name = "omarchy-plymouth-themes";
    paths = [plymouth] ++ (import ../packages.nix {inherit pkgs config lib;}).plymouthThemes;
  };
  plymouthConfig = pkgs.writeText "plymouthd.conf" ''
    [Daemon]
    ShowDelay=0
    DeviceTimeout=8
    Theme=${cfg.seamless_boot.plymouth_theme}
  '';
  # etc/systemd/system/plymouth-{poweroff,reboot,halt,kexec}.service. Upstream
  # replaces the package's units, without After=getty@tty1.service and
  # display-manager.service: Plymouth starts at the beginning of shutdown while
  # the compositor is still alive, takes DRM master through a KD_GRAPHICS VT
  # switch (default/splash/shutdown-handoff), and shows shutdown.png before
  # omarchy-shutdown-splash.service lets the sessions exit.
  plymouthShutdownUnit = description: before: mode: {
    inherit description;
    wantedBy = [before];
    after = ["plymouth-start.service"];
    before = ["systemd-${lib.removeSuffix ".target" before}.service"];
    unitConfig = {
      DefaultDependencies = false;
      ConditionKernelCommandLine = "!plymouth.enable=0";
      ConditionVirtualization = "!container";
    };
    path = [pkgs.python3];
    serviceConfig = {
      TimeoutStartSec = "5s";
      ExecStartPre = "-${rootFiles}/shutdown-handoff";
      ExecStart = "${plymouth}/sbin/plymouthd --mode=${mode} --attach-to-session --tty=/dev/tty63";
      ExecStartPost = [
        "-${plymouth}/bin/plymouth show-splash"
        "-${plymouth}/bin/plymouth --ping"
      ];
      Type = "forking";
      RemainAfterExit = true;
    };
  };

  # systemd-ask-password-console.{path,service} stay away while the splash's
  # agent answers.
  consoleAgentGate = {
    after = ["omarchy-splash.service"];
    unitConfig.ConditionPathExists = "!/run/omarchy-splash/agent";
  };
in {
  config = lib.mkIf enabled {
    # Upstream runs the splash only with splash on the kernel command line, as
    # the Plymouth module adds it.
    boot.kernelParams = ["splash"];

    boot.initrd.systemd = {
      extraBin = {
        # The scripts' #!/usr/bin/ash. /usr/bin is the initrd's /bin.
        ash = "${busybox}/bin/busybox";
        # The encrypt hook's plymouth client, which agent calls here.
        plymouth = "${bootFiles}/plymouth";
      };

      storePaths = [
        busybox
        splashBin
        bootFiles
        "${initrdSystemd}/lib/systemd/systemd-reply-password"
        # What Qt and Quickshell load at run time, which no ELF dependency
        # names.
        "${qtbase}/lib/qt-6/plugins/platforms/libqwayland.so"
        "${qtbase}/lib/qt-6/plugins/wayland-shell-integration/libxdg-shell.so"
        "${qml}/QtQml/qmldir"
        "${qml}/QtQml/libqmlplugin.so"
        "${qml}/QtQml/Models/qmldir"
        "${qml}/QtQml/Models/libmodelsplugin.so"
        "${qml}/QtQml/WorkerScript/qmldir"
        "${qml}/QtQml/WorkerScript/libworkerscriptplugin.so"
        "${qml}/QtQuick/qmldir"
        "${qml}/QtQuick/libqtquick2plugin.so"
        "${qml}/QtQuick/Shapes/qmldir"
        "${qml}/QtQuick/Shapes/libqmlshapesplugin.so"
        "${quickshellPkg}/lib/qt-6/qml/Quickshell"
        # The XKB data and the compose tables at the paths libxkbcommon was
        # built with, and libinput's quirks.
        "${pkgs.xkeyboard_config}/etc/X11/xkb"
        "${pkgs.xkeyboard_config}/share/X11/xkb"
        "${pkgs.libx11.out}/share/X11/locale"
        "${pkgs.libinput.out}/share/libinput"
        # The font a shown password is drawn in (ui/Splash.qml).
        "${pkgs.noto-fonts}/share/fonts/noto/NotoSansMono.ttf"
      ];

      contents = {
        "/usr/lib/omarchy-splash".source = bootFiles;
        # The pointer's arrow (sway.conf), at its own path.
        "/usr/share/icons/Adwaita/cursors/default".source = "${pkgs.adwaita-icon-theme}/share/icons/Adwaita/cursors/default";
      };

      services.omarchy-splash = {
        description = "Omarchy boot splash";
        wantedBy = ["sysinit.target"];
        wants = ["omarchy-splash-agent.service"];
        after = ["systemd-udev-trigger.service" "systemd-udevd.service"];
        unitConfig = {
          DefaultDependencies = false;
          ConditionKernelCommandLine = ["splash" "!plymouth.enable=0"];
          # The splash stays up over switch_root, until the real root's
          # omarchy-splash-stop.service. Isolating initrd-switch-root.target
          # leaves it, and the last kill of the initrd spares it.
          IgnoreOnIsolate = true;
          SurviveFinalKillSignal = true;
        };
        serviceConfig = {
          Type = "simple";
          ExecStartPre = "/usr/lib/omarchy-splash/start";
          ExecStart = "/usr/lib/omarchy-splash/launch";
          Environment = environment;
        };
      };

      services.omarchy-splash-agent = {
        description = "Give password questions to the Omarchy boot splash";
        after = ["omarchy-splash.service"];
        before = ["shutdown.target" "initrd-switch-root.target" "emergency.service"];
        conflicts = ["shutdown.target" "initrd-switch-root.target" "emergency.service"];
        unitConfig = {
          DefaultDependencies = false;
          ConditionPathExists = "/run/omarchy-splash/agent";
        };
        serviceConfig = {
          ExecStart = "/usr/lib/omarchy-splash/agent";
          Environment = environment;
        };
      };

      services.omarchy-splash-late = {
        description = "Leave the Omarchy boot splash up for the real root";
        wantedBy = ["initrd.target"];
        before = ["initrd.target"];
        after = ["initrd-fs.target" "omarchy-splash.service"];
        unitConfig = {
          DefaultDependencies = false;
          ConditionPathExists = "/run/omarchy-splash";
        };
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "/usr/lib/omarchy-splash/late";
          Environment = environment;
        };
      };

      # run_emergencyhook: an emergency shell takes the splash down.
      services.emergency.serviceConfig.ExecStartPre = ["-${withPath "/usr/lib/omarchy-splash/stop"}"];

      paths.systemd-ask-password-console = consoleAgentGate;
      services.systemd-ask-password-console = consoleAgentGate;
    };

    boot.initrd.services.udev.packages = [
      # libinput needs input devices tagged as such.
      (pkgs.runCommand "omarchy-splash-udev-rules" {} ''
        mkdir -p $out/etc/udev/rules.d
        cp ${initrdSystemd}/lib/udev/rules.d/60-input-id.rules $out/etc/udev/rules.d/
      '')
    ];

    # Nix deviation: the NixOS kernel builds evdev as a module, and the default
    # initrd leaves it out. sway reads every key and pointer through its
    # /dev/input/event* nodes.
    boot.initrd.kernelModules = ["evdev"];

    # Touchpads and pointers (the default initrd modules bring only USB HID
    # and the PS/2 keyboard): I2C HID, Intel THC, PS/2 and I2C mice and
    # touchpads, Synaptics RMI4, the Intel LPSS (and idma64 DMA) and I2C/SMBus
    # controllers they sit on, and Intel pinctrl for their GPIO IRQs. Upstream
    # takes every module under those directories. NixOS names modules, so
    # this is that list for the x86 kernels. vfat and its code pages read the
    # colors from the ESP (start).
    boot.initrd.availableKernelModules =
      [
        "i2c_hid_acpi"
        "i2c_hid_of"
        "intel_thc"
        "intel_quicki2c"
        "intel_quickspi"
        "appletouch"
        "bcm5974"
        "cyapatp"
        "elan_i2c"
        "psmouse"
        "synaptics_i2c"
        "synaptics_usb"
        "rmi_core"
        "rmi_i2c"
        "rmi_smbus"
        "rmi_spi"
        "vfat"
        "nls_cp437"
        "nls_iso8859_1"
      ]
      ++ lib.optionals pkgs.stdenv.hostPlatform.isx86 [
        "intel_lpss"
        "intel_lpss_pci"
        "intel_lpss_acpi"
        "idma64"
        "i2c_designware_pci"
        "i2c_i801"
        "i2c_piix4"
        "i2c_amd_mp2_pci"
        "i2c_amd_mp2_plat"
        "pinctrl_alderlake"
        "pinctrl_broxton"
        "pinctrl_cannonlake"
        "pinctrl_cedarfork"
        "pinctrl_denverton"
        "pinctrl_elkhartlake"
        "pinctrl_emmitsburg"
        "pinctrl_geminilake"
        "pinctrl_icelake"
        "pinctrl_jasperlake"
        "pinctrl_lakefield"
        "pinctrl_lewisburg"
        "pinctrl_lynxpoint"
        "pinctrl_meteorlake"
        "pinctrl_meteorpoint"
        "pinctrl_sunrisepoint"
        "pinctrl_tigerlake"
      ];

    # The splash's unit carries its state over switch_root into the real root.
    # Nothing starts this unit here. It exists so that the isolate of the
    # default target does not stop the splash that the initrd started.
    systemd.services.omarchy-splash = {
      description = "Omarchy boot splash";
      unitConfig = {
        DefaultDependencies = false;
        IgnoreOnIsolate = true;
      };
      serviceConfig.ExecStart = "${pkgs.coreutils}/bin/true";
      restartIfChanged = false;
      stopIfChanged = false;
    };

    # The unit the late hook writes into /run/systemd/system upstream. It runs
    # the real root's copy of stop.
    systemd.services.omarchy-splash-stop = {
      description = "Take down the boot splash";
      wantedBy = ["graphical.target" "multi-user.target" "emergency.target" "rescue.target"];
      after = ["systemd-user-sessions.service"];
      before = ["display-manager.service" "getty@tty1.service" "emergency.service" "rescue.service"];
      path = [pkgs.procps pkgs.kbd pkgs.util-linux quickshellPkg];
      unitConfig = {
        # sysinit.target conflicts with emergency mode; do not pull it in here.
        DefaultDependencies = false;
        ConditionPathExists = "/run/omarchy-splash/handoff";
      };
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "-${pkgs.bash}/bin/sh ${rootFiles}/stop";
      };
      restartIfChanged = false;
    };

    # After switch_root, seatd may not be able to reopen the VT to restore it.
    # Reset the emergency console through systemd before it asks for input.
    systemd.services.emergency.serviceConfig.TTYReset = true;

    # etc/systemd/system/omarchy-splash-hold.service: keeps the boot splash on
    # its displays from its stop until the login screen or the desktop has
    # them (default/splash/hold).
    systemd.services.omarchy-splash-hold = {
      description = "Keep the boot splash on screen for the login screen or desktop";
      wantedBy = ["graphical.target"];
      # Started with the stop, so that its time limit counts from there, once
      # logind is up to say when a session has taken the displays.
      after = ["systemd-user-sessions.service" "systemd-logind.service"];
      before = ["omarchy-splash-stop.service"];
      # No compositor follows without a display manager, or once it has
      # stopped.
      bindsTo = ["display-manager.service"];
      path = [pkgs.python3 pkgs.inotify-tools pkgs.procps];
      unitConfig.ConditionPathExists = "/run/omarchy-splash/handoff";
      serviceConfig = {
        Type = "notify";
        NotifyAccess = "all";
        # The stop waits for it.
        TimeoutStartSec = 5;
        ExecStart = "${rootFiles}/hold";
        RuntimeDirectory = "omarchy-splash-hold";
        SyslogIdentifier = "omarchy-splash-hold";
      };
      restartIfChanged = false;
    };

    # The shutdown splash: Plymouth's config, as the NixOS Plymouth module
    # writes it, and upstream's shutdown units.
    environment.etc = {
      "plymouth/plymouthd.conf".source = plymouthConfig;
      "plymouth/plymouthd.defaults".source = "${plymouth}/share/plymouth/plymouthd.defaults";
      "plymouth/themes".source = "${plymouthThemes}/share/plymouth/themes";
      "plymouth/plugins".source = "${plymouth}/lib/plymouth";
    };
    systemd.services.plymouth-poweroff = plymouthShutdownUnit "Show Plymouth Power Off Screen" "poweroff.target" "shutdown";
    systemd.services.plymouth-reboot = plymouthShutdownUnit "Show Plymouth Reboot Screen" "reboot.target" "reboot";
    systemd.services.plymouth-halt = plymouthShutdownUnit "Show Plymouth Halt Screen" "halt.target" "shutdown";
    systemd.services.plymouth-kexec = plymouthShutdownUnit "Show Plymouth Reboot with kexec Screen" "kexec.target" "shutdown";

    # etc/systemd/system/omarchy-shutdown-splash.service: holds graphical
    # sessions and the display manager open on shutdown until Plymouth has
    # taken over the displays with shutdown.png. ExecStop waits for any active
    # plymouth-*.service start job. It has no ordering on those units: an
    # ordering between a stopping unit and a starting unit makes the stop
    # finish first, which would invert the handoff.
    systemd.services.omarchy-shutdown-splash = {
      description = "Keep graphical sessions alive until Plymouth takes over on shutdown";
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStop = "${rootFiles}/shutdown-handoff wait";
        TimeoutStopSec = "5s";
        SyslogIdentifier = "omarchy-shutdown-splash";
      };
    };
    # greetd.service.d/20-, user@.service.d/30- and
    # session-.scope.d/10-omarchy-shutdown-splash.conf: the display manager,
    # the user managers (which own the compositors) and the login sessions
    # stop after omarchy-shutdown-splash.service.
    systemd.services.greetd = {
      wants = ["omarchy-shutdown-splash.service"];
      before = ["omarchy-shutdown-splash.service"];
    };
    systemd.services."user@" = {
      overrideStrategy = "asDropin";
      wants = ["omarchy-shutdown-splash.service"];
      before = ["omarchy-shutdown-splash.service"];
    };
    systemd.units."session-.scope" = {
      overrideStrategy = "asDropin";
      text = ''
        [Unit]
        Before=omarchy-shutdown-splash.service
      '';
    };
    systemd.tmpfiles.settings.omarchy-plymouth = {
      "/run/plymouth".d = {
        mode = "0755";
        user = "root";
        group = "root";
      };
      "/run/plymouth/plymouthd.defaults"."L+".argument = "/etc/plymouth/plymouthd.defaults";
      "/run/plymouth/themes"."L+".argument = "/etc/plymouth/themes";
      "/run/plymouth/plugins"."L+".argument = "/etc/plymouth/plugins";
    };

    # The theme's colors reach the ESP on the next theme change
    # (omarchy-theme-set-splash-colors). Until then, this copies the login
    # screen's copy there once.
    systemd.tmpfiles.rules = [
      "C ${esp}/loader/credentials/omarchy-splash.cred - - - - /var/lib/omarchy/login/colors"
    ];
  };
}
