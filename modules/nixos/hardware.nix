{
  config,
  pkgs,
  lib,
  ...
}: let
  hw = config.omarchy.hardware;

  # The v4l2-relayd command line the Cam Link drop-in runs. Kept out of the
  # unit text so the shell's own ${...} expansions are not Nix interpolations.
  camlinkRelay = pkgs.writeShellScript "omarchy-camlink-relay" ''
    DEVICE=$(${pkgs.gnugrep}/bin/grep -l -m1 -E "^$CARD_LABEL$" /sys/devices/virtual/video4linux/*/name | ${pkgs.coreutils}/bin/cut -d/ -f6)
    exec ${pkgs.v4l2-relayd}/bin/v4l2-relayd -i "$VIDEOSRC" ''${SPLASHSRC:+-s "$SPLASHSRC"} \
      -o "appsrc name=appsrc caps=video/x-raw,format=$FORMAT,width=$WIDTH,height=$HEIGHT,framerate=$FRAMERATE ! videoconvert ! v4l2sink name=v4l2sink sync=false device=/dev/$DEVICE" \
      $EXTRA_OPTS
  '';

  # The FaceTime HD driver that upstream's facetimehd-dkms builds: the master
  # commit with the suspend teardown fix, plus the Omarchy patch for a failed
  # probe at resume. nixpkgs ships the older 0.7.2 tag.
  facetimehd = config.boot.kernelPackages.facetimehd.overrideAttrs (old: {
    name = "facetimehd-0.7.2-unstable-2026-11-20-${config.boot.kernelPackages.kernel.version}";
    version = "0.7.2-unstable-2026-11-20";
    src = pkgs.fetchFromGitHub {
      owner = "patjak";
      repo = "facetimehd";
      rev = "4159eef064e4170cbd94fd6c633cbd04bf589c4d";
      hash = "sha256-btVz62XuFdsIE1AGVZkKVGs/JL1dY4AYWjDNwuZHZig=";
    };
    patches =
      (old.patches or [])
      ++ [../../packages/facetimehd-patches/0001-Clear-the-PCI-driver-data-when-a-probe-fails-after-s.patch];
  });

  # The hibernating sleep units run bin/omarchy-system-sleep-facetimehd as
  # root. Upstream calls it as /usr/bin/omarchy-system-sleep-facetimehd, which
  # NixOS does not have. The Omarchy bin dir is on PATH for
  # omarchy-notification-send.
  facetimehdSleep = pkgs.writeShellScript "omarchy-system-sleep-facetimehd" ''
    PATH=${lib.makeBinPath [pkgs.coreutils pkgs.gnused pkgs.gawk pkgs.kmod pkgs.util-linux config.systemd.package]}:/run/current-system/sw/bin:${../../bin}:$PATH

    ${builtins.readFile ../../bin/omarchy-system-sleep-facetimehd}
  '';
in {
  config = lib.mkMerge [
    # Apple Macs with Broadcom Wi-Fi
    # Mirrors install/hardware/apple/fix-brcmfmac-supplicant.sh. Upstream detects
    # the PCI IDs at install time; on Nix this is a per-machine opt-in.
    (lib.mkIf hw.apple_brcmfmac_supplicant.enable {
      boot.extraModprobeConfig = ''
        # Broadcom's firmware supplicant and authenticator fail the WPA four-way
        # handshake on Apple hardware, which surfaces as a rejected password.
        # Disable both so wpa_supplicant performs the handshake instead.
        options brcmfmac feature_disable=0x82000
      '';
    })

    # ASUS ExpertBook B9406 (Panther Lake / Xe3) display + touchpad fixes
    # Mirrors install/config/hardware/asus/fix-asus-ptl-b9406-{display,touchpad}.sh
    (lib.mkIf hw.asus_b9406.enable {
      boot.kernelParams = [
        "xe.enable_panel_replay=0"
        "xe.enable_dpcd_backlight=1"
      ];

      environment.etc."libinput/asus-expertbook-b9406.quirks".text = ''
        [ASUS ExpertBook B9406 Touchpad]
        MatchBus=i2c
        MatchUdevType=touchpad
        MatchVendor=0x093A
        MatchProduct=0x4F05
        MatchDMIModalias=dmi:*svnASUS*:pn*B9406*
        AttrEventCode=-ABS_MT_PRESSURE;-ABS_PRESSURE;
      '';
    })

    # ASUS ROG Flow Z13 (GZ302) detachable keyboard touchpad
    # Mirrors install/config/hardware/asus/fix-z13-touchpad.sh
    (lib.mkIf hw.asus_z13.enable {
      services.udev.extraRules = ''
        ACTION=="add|change", KERNEL=="event*", ATTRS{idVendor}=="0b05", ATTRS{idProduct}=="1a30", ENV{ID_INPUT_TOUCHPAD}=="1", ENV{ID_INPUT_TOUCHPAD_INTEGRATION}="internal"
      '';
    })

    # Intel Panther Lake FRED
    # Mirrors install/config/hardware/intel/fred.sh
    (lib.mkIf hw.intel_ptl_fred.enable {
      boot.kernelParams = ["fred=on"];
    })

    # ASUS Zenbook UX5406AA (Panther Lake / Xe3) display backlight
    # Mirrors install/config/hardware/asus/fix-asus-ptl-display-backlight.sh.
    # Without xe.enable_dpcd_backlight=1 the panel reads as PWM-only from VBT
    # but actually wants DPCD AUX, so brightness is effectively binary.
    (lib.mkIf hw.asus_zenbook_ux5406aa.enable {
      boot.kernelParams = ["xe.enable_dpcd_backlight=1"];
    })

    # Intel hardware video acceleration (Panther Lake, Wildcat Lake and older)
    # Mirrors install/hardware/intel/video-acceleration.sh
    (lib.mkIf hw.intel_ptl_video_accel.enable {
      hardware.graphics = {
        enable = true;
        extraPackages = with pkgs; [
          intel-media-driver
          vpl-gpu-rt
        ];
      };
    })

    # Sound Open Firmware for non-XPS Intel PTL audio DSP
    # Mirrors install/config/hardware/intel/sof-firmware.sh
    (lib.mkIf hw.intel_ptl_sof_firmware.enable {
      hardware.firmware = [pkgs.sof-firmware];
    })

    # Elgato Cam Link 4K as a fixed 16:9 virtual camera
    # Mirrors install/hardware/fix-elgato-camlink-4k.sh plus the udev rule,
    # v4l2-relayd drop-in and loopback unit it installs. Browsers ask the raw
    # node for 640x480, which it fills by cropping, and the 4:3 frame is then
    # stretched into a 16:9 tile. Hide the raw node and relay it at 1280x720
    # under the same name.
    (lib.mkIf hw.elgato_camlink_4k.enable {
      boot.extraModulePackages = [config.boot.kernelPackages.v4l2loopback];

      # The module's own default device would otherwise show up in browsers as
      # "Dummy video device" on machines without another relay.
      boot.extraModprobeConfig = ''
        options v4l2loopback exclusive_caps=1
      '';

      environment.systemPackages = [pkgs.v4l2-relayd pkgs.v4l-utils];

      # The v4l2-relayd@.service template ships with the package.
      systemd.packages = [pkgs.v4l2-relayd];

      environment.etc."v4l2-relayd.d/camlink.conf".text = ''
        # Elgato Cam Link 4K relayed as a fixed 16:9 virtual camera. Browser
        # meeting apps send 720p at most; raise WIDTH/HEIGHT (up to 3840x2160)
        # for apps that can use more.
        VIDEOSRC="v4l2src device=/dev/camlink4k"
        FORMAT=NV12
        WIDTH=1280
        HEIGHT=720
        FRAMERATE=30/1
        CARD_LABEL="Cam Link 4K"
      '';

      # Keep the raw capture node away from users and hand it to the
      # v4l2-relayd instance. Sorted after 70-uaccess adds the tag and before
      # 73-seat-late applies its ACL.
      services.udev.extraRules = ''
        SUBSYSTEM=="video4linux", ENV{ID_VENDOR_ID}=="0fd9", ENV{ID_MODEL}=="Cam_Link_4K", ENV{ID_V4L_CAPABILITIES}==":capture:", \
          TAG-="uaccess", OWNER="root", GROUP="root", MODE="0600", SYMLINK+="camlink4k", \
          TAG+="systemd", ENV{SYSTEMD_ALIAS}="/dev/camlink4k", ENV{SYSTEMD_WANTS}="v4l2-relayd@camlink.service"
      '';

      systemd.services.camlink-4k-loopback = {
        description = "Create the Cam Link 4K virtual camera";
        after = ["systemd-modules-load.service"];
        path = [pkgs.kmod pkgs.v4l-utils pkgs.gnugrep];
        serviceConfig.Type = "oneshot";
        # Reruns on every relay start, so a deleted or unloaded device comes back.
        script = ''
          modprobe v4l2loopback
          grep -qsx "Cam Link 4K" /sys/devices/virtual/video4linux/*/name ||
            v4l2loopback-ctl add -n "Cam Link 4K" -x 1
        '';
      };

      # A drop-in on the packaged template instance, written as an /etc file
      # because systemd.services cannot name a template instance.
      environment.etc."systemd/system/v4l2-relayd@camlink.service.d/camlink.conf".text = ''
        [Unit]
        # udev starts this when the Cam Link 4K appears. Only the device's stop
        # is tied in: a start dependency on it would leave a job waiting
        # whenever the base v4l2-relayd.service is started with no Cam Link
        # attached.
        ConditionPathExists=/dev/camlink4k
        StopPropagatedFrom=dev-camlink4k.device
        Requires=camlink-4k-loopback.service
        After=camlink-4k-loopback.service

        [Service]
        RestartSec=2
        # The packaged command line, plus sync=false on the sink. v4l2src stamps
        # each frame with its capture time, so by the time it reaches the sink it
        # is already past due and a synced sink drops every one of them.
        ExecStart=
        ExecStart=${camlinkRelay}
      '';
    })

    # Keyboard top row: media keys or F1-F12 by default
    # Mirrors bin/omarchy-keyboard-toprow, which install/hardware/fix-fkeys.sh
    # runs with mediakeys on a fresh install. Three drivers keep Fn-lock on the
    # host and set it again at every boot from a module option: hid_asus,
    # asus_wmi and hid_apple. NixOS also puts this modprobe config in the
    # initrd, where hid_asus and hid_apple can load.
    (lib.mkIf (hw.keyboard_toprow != null) (let
      fnkeys = hw.keyboard_toprow == "fnkeys";
      fnmode =
        if fnkeys
        then "2"
        else "1";
      fnlock =
        if fnkeys
        then "1"
        else "0";
      first =
        if fnkeys
        then "F1-F12"
        else "the media keys";
      second =
        if fnkeys
        then "the media keys"
        else "F1-F12";
    in {
      boot.extraModprobeConfig = ''
        # Written by omarchy-keyboard-toprow: the top row sends ${first} by default,
        # and Fn (Fn+Esc to lock it) gives ${second}.
        options hid_apple fnmode=${fnmode}
        options hid_asus fnlock_default=${fnlock}
        options asus_wmi fnlock_default=${fnlock}
      '';
    }))

    # Lenovo Yoga Pro 7 14IAH10 bass speaker pin quirk
    # Mirrors install/config/hardware/lenovo/fix-yoga-pro7-bass-speakers.sh
    (lib.mkIf hw.lenovo_yoga_pro7_bass.enable {
      boot.extraModprobeConfig = ''
        options snd-sof-intel-hda-generic hda_model=alc287-yoga9-bass-spk-pin
      '';
    })

    # HP ZBook Ultra G3a: speakers, microphones, display and resume.
    # Upstream ships default/alsa/ucm2 in omarchy-settings.
    # On Nix this is a per-machine opt-in, as for the other laptops here.
    (lib.mkIf hw.hp_zbook_ultra_g3a.enable (let
      # alsa-ucm-conf with the Omarchy machine profile on top. ALSA reads one
      # ucm2 tree, so the profile cannot sit in a directory of its own.
      ucm2 = pkgs.runCommand "alsa-ucm-conf-omarchy" {} ''
        mkdir -p $out/share/alsa
        cp -R ${pkgs.alsa-ucm-conf}/share/alsa/ucm2 $out/share/alsa/ucm2
        chmod -R u+w $out/share/alsa/ucm2
        cp -RP ${../../default/alsa/ucm2}/. $out/share/alsa/ucm2/
      '';
      ucm2Dir = "${ucm2}/share/alsa/ucm2";
    in {
      environment.sessionVariables.ALSA_CONFIG_UCM2 = ucm2Dir;
      systemd.user.services.pipewire.environment.ALSA_CONFIG_UCM2 = ucm2Dir;
      systemd.user.services.wireplumber.environment.ALSA_CONFIG_UCM2 = ucm2Dir;

      # install/hardware/hp/fix-hp-zbook-ultra-g3a-{display,sleep}.sh, for the
      # 16 inch model. Memory stutter off stops the horizontal-line glitches
      # when the GPU saturates memory bandwidth. IOMMU passthrough lets HP's
      # Opal unlock SMI finish, so a resume takes under a second instead of
      # about 80. Upstream stopped disabling the internal Bluetooth USB port.
      boot.kernelParams = ["amdgpu.dcdebugmask=0x2" "iommu.passthrough=1"];
    }))

    # Intel Meteor Lake AX211 Wi-Fi 6E (PCI 8086:7e40): power save on.
    # Mirrors install/hardware/intel/fix-ax211-wifi-powersave.sh. Upstream
    # matches the AX211 interface names it finds at install time. NixOS writes
    # the config at build time, before the interface exists, so it uses the
    # fallback match of the upstream script. Do not enable this option on a
    # machine that also has an Intel Wi-Fi 7 card (BE200, BE201, BE211).
    (lib.mkIf hw.intel_ax211_wifi_powersave.enable {
      # NetworkManager reads the [connection] section last, so this section
      # overrides the global wifi.powersave = 2 from tuning.nix.
      networking.networkmanager.settings."connection-intel-ax211-wifi-powersave" = {
        "match-device" = "driver:iwlwifi";
        "wifi.powersave" = 3;
      };
    })

    # MediaTek MT7925 and AMD RZ717 Wi-Fi 7 and Bluetooth cards (PCI 14c3:7925,
    # 14c3:0717). Mirrors install/hardware/fix-mt7925-bluetooth.sh and
    # default/systemd/system/omarchy-mt7925-bluetooth-shutdown.service. The
    # Bluetooth interface can lock up across a warm reboot. Unloading btusb and
    # btmtk at shutdown runs btmtk_usb_shutdown(), so the adapter starts
    # correctly at the next boot.
    (lib.mkIf hw.mediatek_mt7925_bluetooth.enable {
      systemd.services.omarchy-mt7925-bluetooth-shutdown = {
        description = "Unload MediaTek MT7925 Bluetooth before shutdown or reboot";
        before = ["bluetooth.service"];
        wantedBy = ["multi-user.target"];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = "${pkgs.coreutils}/bin/true";
          ExecStop = "-${pkgs.kmod}/bin/modprobe -r btusb btmtk";
          TimeoutStopSec = 3;
        };
      };
    })

    # Razer laptops: the keyboard lighting follows the theme.
    # Mirrors install/hardware/razer.sh, which installs the OpenRazer kernel
    # modules and udev rules and adds the user to the openrazer group. Upstream
    # does not run the OpenRazer daemon, so hardware.openrazer is not used.
    # bin/omarchy-theme-set-keyboard-razer writes the color.
    # install/hardware/amd/rocm.sh: AMD's counterparts of nvidia-smi. btop-rocm
    # replaces btop in modules/packages.nix.
    (lib.mkIf hw.amd_gpu.enable {
      environment.systemPackages = with pkgs.rocmPackages; [rocminfo amdsmi rocm-smi];
    })

    (lib.mkIf hw.razer.enable {
      boot.extraModulePackages = [config.boot.kernelPackages.openrazer];
      services.udev.packages = [config.boot.kernelPackages.openrazer];
      users.groups.openrazer.members = [config.omarchy.username];
    })

    # Broadcom FaceTime HD camera on Intel Macs (PCI 14e4:1570).
    # Mirrors install/hardware/apple/fix-facetimehd.sh. Upstream builds the
    # driver with DKMS, and facetimehd-firmware-fetcher downloads the firmware
    # and the calibration files from Apple on the Mac. On NixOS the nixpkgs
    # firmware packages download the same files from Apple at build time.
    # Both are unfree. hardware.facetimehd is not used, because it unloads the
    # driver at each suspend, and upstream does that only for hibernation.
    (lib.mkIf hw.apple_facetimehd.enable {
      boot.extraModulePackages = [facetimehd];
      hardware.firmware = [pkgs.facetimehd-firmware pkgs.facetimehd-calibration];

      # default/systemd/system/omarchy-facetimehd-hibernate.conf: the driver
      # hangs the hibernation freeze. Unload it first, and stop the sleep when
      # an app has the camera open.
      systemd.services = lib.genAttrs ["systemd-hibernate" "systemd-hybrid-sleep" "systemd-suspend-then-hibernate"] (_: {
        serviceConfig = {
          ExecStartPre = ["${facetimehdSleep} pre"];
          ExecStopPost = ["${facetimehdSleep} post"];
          # The sleep units allow post 5 s. It waits up to 10 s for the driver
          # lock and a short time for the camera.
          TimeoutStopSec = "30s";
        };
      });
    })
  ];
}
