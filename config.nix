lib: {
  omarchyOptions = {
    username = lib.mkOption {
      type = lib.types.str;
      description = "Main user's username (system login name)";
      example = "alice";
    };
    full_name = lib.mkOption {
      type = lib.types.str;
      description = "Main user's full name";
    };
    email_address = lib.mkOption {
      type = lib.types.str;
      description = "Main user's email address";
    };
    theme = lib.mkOption {
      type = lib.types.enum [
        "tokyo-night"
        "kanagawa"
        "everforest"
        "catppuccin"
        "catppuccin-latte"
        "rose-pine"
        "rose-pine-dawn"
        "rose-pine-moon"
        "nord"
        "gruvbox"
        "gruvbox-light"
        "flexoki-light"
        "matte-black"
        "ethereal"
        "hackerman"
        "jade-horse"
        "ristretto"
        "miasma"
        "vantablack"
        "white"
        "retro-82"
        "lumon"
        "lupine"
        "solitude"
        "last-horizon"
        "starship"
      ];
      default = "tokyo-night";
      description = "Theme to use for Omarchy configuration";
    };
    region = lib.mkOption {
      type = lib.types.enum ["global" "cn"];
      default = "global";
      description = ''
        The edition this machine is for, as upstream's /etc/omarchy/region
        (docs/regions.md). `global` has no regional additions.

        `cn` is the China edition. It writes /etc/omarchy/region, so the
        Hyprland hotkeys, the menus and `omarchy-region` follow it. It sets
        the developer-tool mirrors in /etc/environment.d, seeds the RubyGems,
        Bundler, Composer and Cargo mirror files into the home, and starts on
        the Jade Horse theme. It also puts a China mirror of cache.nixos.org
        first in the Nix substituters, in place of upstream's pacman mirrors.
      '';
    };
    primary_font = lib.mkOption {
      type = lib.types.str;
      default = "Liberation Sans 11";
    };
    vscode_settings = lib.mkOption {
      type = lib.types.attrs;
      default = {};
    };
    monitors = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
    };
    scale = lib.mkOption {
      type = lib.types.int;
      default = 2;
      description = "Display scale factor (1 for 1x displays, 2 for 2x displays)";
    };
    shell = lib.mkOption {
      type = lib.types.submodule {
        options = {
          workspace_count = lib.mkOption {
            type = lib.types.ints.between 1 20;
            default = 10;
            description = ''
              How many workspaces the bar's workspace widget shows. Omarchy binds
              SUPER + 1..0 to the first ten and ships no more, so 10 is the
              upstream default. Raise it only if you also bind the extra
              workspaces yourself (for example SUPER + F1..F10 through
              `wayland.windowManager.hyprland.extraConfig`) — this option only
              teaches the bar to display them.
            '';
          };
        };
      };
      default = {};
      description = "Omarchy shell (Quickshell) tweaks";
    };
    browser = lib.mkOption {
      type = lib.types.enum ["chromium" "chrome" "brave"];
      default = "chromium";
      description = "Browser to use for web browsing. Omarchy 4.6 starts new installs on Google Chrome and offers existing Chromium users the switch.";
    };
    terminal = lib.mkOption {
      type = lib.types.enum ["ghostty" "alacritty" "kitty" "foot"];
      default = "ghostty";
      description = "Terminal emulator to use. foot is Omarchy 4 (quattro)'s default; it accepts xterm-style `-e` so the terminal keybinds work unchanged.";
    };
    containers = lib.mkOption {
      type = lib.types.submodule {
        options = {
          sudoless_docker = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = ''
              Add the user to the docker group so docker works without a prompt.
              The docker group is root-equivalent, so upstream Omarchy leaves it
              off by default and gates Docker access behind a polkit prompt.
            '';
          };
        };
      };
      default = {};
      description = "Container (Docker) configuration";
    };
    office_suite = lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Enable LibreOffice office suite";
          };
        };
      };
      default = {};
      description = "Office suite configuration";
    };
    gaming = lib.mkOption {
      type = lib.types.submodule ({config, ...}: {
        options = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Enable gaming support umbrella (Steam, controllers, GPU 32-bit libs default-on; opt-in for Heroic/Lutris/Moonlight/Retroarch/Xbox Cloud/GeForce Now).";
          };
          steam.enable = lib.mkOption {
            type = lib.types.bool;
            default = config.enable;
            description = "Install Steam with Proton-GE, Remote Play, and dedicated server firewall openings.";
          };
          heroic.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Install Heroic Games Launcher (Epic / GOG / Amazon Prime).";
          };
          lutris.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Install Lutris with Wine/Winetricks (Battle.net is added through Lutris install scripts at runtime).";
          };
          moonlight.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Install Moonlight game streaming client.";
          };
          retroarch.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Install RetroArch with assets and a default selection of libretro cores.";
          };
          xboxCloud.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Install Xbox Cloud Gaming web app launcher.";
          };
          geforceNow.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Install GeForce NOW web app launcher.";
          };
          xboxControllers.enable = lib.mkOption {
            type = lib.types.bool;
            default = config.enable;
            description = "Enable Xbox controller support (xone, xpadneo, udev rules).";
          };
          gpuLib32.enable = lib.mkOption {
            type = lib.types.bool;
            default = config.enable;
            description = "Enable 32-bit graphics libraries (required by many games).";
          };
        };
      });
      default = {};
      description = "Gaming configuration";
    };
    nvidia = lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Enable NVIDIA GPU support with proprietary drivers";
          };
        };
      };
      default = {};
      description = "NVIDIA GPU configuration";
    };
    quick_app_bindings = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      description = ''
        Extra single keystroke key bindings to launch apps, in hyprlang
        "MODS, KEY, Description, exec, command" form.

        These become extra o.bind() calls on top of the Omarchy defaults in
        default/hypr/bindings/applications.lua. Hyprland's Lua binder appends,
        it does not replace. A combo that Omarchy already binds therefore fires
        twice. Keep upstream combos out of this list. To change the app behind
        a default binding, set omarchy.terminal or omarchy.browser, or run
        `omarchy default editor`.
      '';
      default = [
        # Omarchy now binds btop (SUPER SHIFT T), the calculator (SUPER SHIFT Q)
        # and SUPER SHIFT I itself, so the list is empty by default.
        # Uncomment if gaming.enable = true (Omarchy binds SUPER SHIFT, S to Google Maps):
        # "SUPER SHIFT ALT, S, Steam, exec, ~/.local/share/omarchy/bin/omarchy-launch-or-focus steam steam"
      ];
    };
    seamless_boot = lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Enable seamless boot experience with Plymouth and auto-login";
          };
          username = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = "Username for auto-login. If not set, uses omarchy.username.";
            example = "dhh";
          };
          plymouth_theme = lib.mkOption {
            type = lib.types.str;
            default = "omarchy";
            description = "Plymouth theme to use for boot splash";
          };
          splash = lib.mkOption {
            type = lib.types.enum ["plymouth" "omarchy"];
            default = "plymouth";
            description = ''
              The boot splash and the disk unlock prompt. "plymouth" uses
              Plymouth with plymouth_theme. "omarchy" uses the Omarchy 4.6
              splash: sway and Quickshell in the systemd initrd draw the logo,
              the unlock prompt and the progress bar, and the splash stays up
              until the login screen or the desktop. With "omarchy", Plymouth
              does not run at boot. It draws only the shutdown screen, as in
              Omarchy.
            '';
          };
          silent_boot = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Enable silent boot (suppress kernel messages)";
          };
        };
      };
      default = {};
      description = "Seamless boot configuration options";
    };
    light_theme_detection = lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Enable automatic light/dark theme switching based on theme/light.mode file";
          };
          light_theme_mappings = lib.mkOption {
            type = lib.types.attrsOf lib.types.str;
            default = {
              "tokyo-night" = "catppuccin-latte";
              "kanagawa" = "rose-pine-dawn";
              "everforest" = "gruvbox-light";
              "catppuccin" = "catppuccin-latte";
              "rose-pine" = "rose-pine-dawn";
              "rose-pine-moon" = "rose-pine-dawn";
              "nord" = "gruvbox-light";
              "gruvbox" = "gruvbox-light";
            };
            description = "Mapping of dark themes to their light counterparts";
          };
        };
      };
      default = {};
      description = "Light theme detection configuration";
    };
    fido2_auth = lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Enable FIDO2/WebAuthn authentication support";
          };
          sudo_auth = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Enable FIDO2 authentication for sudo commands";
          };
          fingerprint_support = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Enable fingerprint authentication support";
          };
        };
      };
      default = {};
      description = "FIDO2 and biometric authentication configuration";
    };
    firewall = lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Enable firewall protection";
          };
          docker_protection = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Enable Docker container firewall protection";
          };
          allow_ssh = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Allow SSH connections";
          };
          allow_dev_ports = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Allow common development ports (3000, 4000, 5000, 8000, 8080, 9000)";
          };
          allowed_tcp_ports = lib.mkOption {
            type = lib.types.listOf lib.types.port;
            default = [];
            description = "Additional TCP ports to allow";
          };
          allowed_udp_ports = lib.mkOption {
            type = lib.types.listOf lib.types.port;
            default = [];
            description = "Additional UDP ports to allow";
          };
        };
      };
      default = {};
      description = "Firewall and security configuration";
    };
    voxtype = lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Enable Voxtype voice dictation support";
          };
          config_file = lib.mkOption {
            type = lib.types.nullOr lib.types.path;
            default = null;
            description = ''
              Seed `~/.config/voxtype/config.toml` from this file instead of the
              Omarchy default. Copied once, never overwritten, so runtime edits
              survive a rebuild. Use it for a personal model choice, an
              `initial_prompt` naming your own jargon, or `[text].replacements`
              for terms the model keeps mishearing — none of which belong in a
              shared default.
            '';
          };
        };
      };
      default = {};
      description = "Voxtype voice dictation configuration";
    };
    hex.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Install Hex as a dictation backend. Hex is open source (MIT) and runs
        its speech model on the device. Pick it in Setup > Defaults >
        Dictation, which runs omarchy-install-dictation-hex. Upstream offers
        Hex as an optional backend too.
      '';
    };
    superwhisper.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Install Superwhisper as a dictation backend. Pick it in Setup >
        Defaults > Dictation, which runs omarchy-install-dictation-superwhisper.

        Upstream installs Superwhisper on every new system and makes it the
        default backend. Omarchy-Nix does not: Superwhisper is proprietary
        (unfree) and sends audio to its cloud by default. Voxtype stays the
        default backend.
      '';
    };
    low_memory.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Tune memory for a machine with 8 GiB of RAM or less: zram as large as
        RAM with zstd, vm.swappiness 100, and Memory Saver forced on in
        Chromium, Chrome and Brave. Upstream install/hardware/low-memory.sh
        turns this on at install time when MemTotal is 9 GiB or less.
      '';
    };
    kernel = lib.mkOption {
      type = lib.types.enum ["default" "zen" "omarchy"];
      default = "default";
      description = ''
        Which kernel to boot.

        `default` leaves `boot.kernelPackages` alone, so you get whatever your
        own configuration or NixOS picks.

        `zen` is nixpkgs' `linux_zen`. It carries much of the scheduler and
        memory-management tuning upstream's kernel does, and it comes from the
        NixOS binary cache.

        `omarchy` builds upstream's own kernel: mainline plus 94 patches and
        Arch's config, which quattro made the default on every machine bar T2
        Macs. It also adds hardware fixes zen has none of, for Panther Lake
        display, Dell XPS SOF audio, ASUS touchpads and AMD pstate.

        There is no binary cache for `omarchy`. Selecting it compiles a kernel
        with -O3 and CONFIG_RUST on this machine, and again on every upstream
        pkgrel bump. Upstream shipped six of those in the package's first four
        days. Budget the time before you turn it on.
      '';
    };

    hardware = lib.mkOption {
      type = lib.types.submodule {
        options = {
          amd_gpu.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "AMD GPUs: AMD's counterparts of nvidia-smi (rocminfo, amd-smi, rocm-smi) and btop built with ROCm, so btop's GPU panel shows the card. Upstream install/hardware/amd/rocm.sh installs these when it finds an AMD GPU on x86.";
          };
          apple_brcmfmac_supplicant.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Apple Macs with Broadcom Wi-Fi: run the WPA handshake in wpa_supplicant instead of the firmware, which fails against WPA2/WPA3 transition-mode access points and reports the password as wrong (brcmfmac feature_disable=0x82000).";
          };
          apple_facetimehd.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Intel Macs with the Broadcom FaceTime HD camera (PCI 14e4:1570): the facetimehd driver, its firmware and calibration files from Apple (unfree, downloaded at build time), and a guard that unloads the driver before hibernation.";
          };
          asus_b9406.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Apply ASUS ExpertBook B9406 (Panther Lake / Xe3) workarounds: panel-replay/dpcd-backlight kernel params and Pixart 093A:4F05 touchpad libinput quirk.";
          };
          asus_z13.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "ASUS ROG Flow Z13 (GZ302) detachable keyboard touchpad fix (mark touchpad as internal so libinput dwt pairs it with the keyboard).";
          };
          asus_zenbook_ux5406aa.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "ASUS Zenbook UX5406AA Panther Lake / Xe3 display backlight fix (xe.enable_dpcd_backlight=1).";
          };
          elgato_camlink_4k.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Elgato Cam Link 4K: hide the raw 4:3 capture node and relay it as a fixed 1280x720 16:9 virtual camera through v4l2-relayd + v4l2loopback.";
          };
          intel_ax211_wifi_powersave.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Intel Meteor Lake AX211 Wi-Fi 6E (PCI 8086:7e40): turn Wi-Fi power save on for iwlwifi devices. Omarchy turns it off for all other cards. On the AX211 it lets the CPU reach Package C10 and saves about 0.7 W. Do not enable it on a machine that also has an Intel Wi-Fi 7 card.";
          };
          intel_ptl_fred.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Enable Intel Panther Lake Flexible Return and Event Delivery (fred=on kernel parameter).";
          };
          intel_ptl_video_accel.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Intel hardware video acceleration via intel-media-driver + libvpl + vpl-gpu-rt. Covers HD/UHD/Iris/Xe/Arc and the newer GPUs that lspci names only \"[Intel Graphics]\": non-Arc Panther Lake and Wildcat Lake.";
          };
          keyboard_toprow = lib.mkOption {
            type = lib.types.nullOr (lib.types.enum ["mediakeys" "fnkeys"]);
            default = null;
            description = ''
              What the keyboard's top row sends by default, on keyboards that
              leave Fn-lock to Linux: ASUS laptops and keyboards (hid_asus,
              asus_wmi) and Apple or Apple-style keyboards such as the Lofree
              Flow (hid_apple). Mirrors `omarchy keyboard toprow`.

              `mediakeys`: the top row sends the media keys, and Fn gives F1-F12.
              Upstream sets this on a fresh install.

              `fnkeys`: the top row sends F1-F12, and Fn gives the media keys.

              `null` leaves the kernel defaults alone. Upstream leaves an
              existing install as it is, so this is the default here.
            '';
          };
          intel_ptl_sof_firmware.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Install Sound Open Firmware for the audio DSP on non-XPS Intel Panther Lake systems (mainline kernel only optdeps it).";
          };
          hp_zbook_ultra_g3a.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "HP ZBook Ultra G3a 16: a UCM profile for the TAS2783 speakers and RT712 microphones, memory stutter off against display glitches, and IOMMU passthrough so resume does not freeze.";
          };
          mediatek_mt7925_bluetooth.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "MediaTek MT7925 or AMD RZ717 Wi-Fi 7 and Bluetooth cards (PCI 14c3:7925, 14c3:0717): unload btusb and btmtk at shutdown, so Bluetooth comes back after a warm reboot.";
          };
          razer.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Razer laptops: the OpenRazer kernel modules and udev rules, and the main user in the openrazer group, so the keyboard lighting follows the theme.";
          };
          lenovo_yoga_pro7_bass.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Lenovo Yoga Pro 7 14IAH10: route audio to the AMP bass speakers via the alc287-yoga9-bass-spk-pin model quirk on snd-sof-intel-hda-generic.";
          };
        };
      };
      default = {};
      description = "Hardware-specific workarounds (off by default; enable per machine).";
    };
  };
}
