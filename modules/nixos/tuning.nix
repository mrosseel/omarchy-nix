{
  config,
  lib,
  pkgs,
  ...
}: let
  lowMemory = config.omarchy.low_memory.enable;
  compressedSwap = config.omarchy.compressed_swap.enable || lowMemory;
  memoryFloor =
    if lowMemory
    then "12.5%"
    else "1G";
  # Upstream pins PATH to /usr when root runs the script (udev, dispatcher).
  # Nix deviation: pin it to the store instead.
  wifiPowersave = pkgs.writeScript "omarchy-network-wifi-powersave" (
    builtins.replaceStrings
    ["export PATH=/usr/local/sbin:/usr/local/bin:/usr/bin:/usr/sbin:/bin:/sbin"]
    ["export PATH=${lib.makeBinPath [pkgs.coreutils pkgs.iw pkgs.networkmanager pkgs.util-linux]}"]
    (builtins.readFile ../../bin/omarchy-network-wifi-powersave)
  );
in {
  # Memory / swap tuning ported from quattro's etc/ drop-ins:
  #   default/systemd/zram-generator.conf.d/90-omarchy.conf
  #   etc/tmpfiles.d/omarchy-zswap.conf
  #   etc/sysctl.d/99-omarchy-sysctl.conf
  #   etc/sysctl.d/90-omarchy-arp.conf
  #   etc/systemd/logind.conf.d/20-inhibit-delay.conf
  #   etc/NetworkManager/conf.d/omarchy-wifi-powersave.conf
  #   etc/NetworkManager/dispatcher.d/90-omarchy-{wifi-powersave,resync-time}
  #   etc/udev/rules.d/99-omarchy-wifi-powersave.rules

  # Compressed swap in RAM, capped at the smaller of half of RAM and 8 GiB.
  # Browser pages and local AI model buffers compress at about 1.6-1.9:1, so a
  # device sized to all of RAM can pin over half of physical memory. lzo-rle
  # cuts swap latency over zstd. Priority sits above the disk swapfile.
  # discard=pages frees swapped pages at runtime without the boot-time scan of
  # the default discard=once.
  #
  # install/hardware/low-memory.sh: on 16 GiB or less, half of RAM runs out of
  # swap well before RAM-backed compression would. There, zram is as large as
  # RAM with zstd (about 3:1 on browser pages) and no cap.
  zramSwap = {
    enable = lib.mkDefault true;
    algorithm = lib.mkDefault (
      if compressedSwap
      then "zstd"
      else "lzo-rle"
    );
    memoryPercent = lib.mkDefault (
      if compressedSwap
      then 100
      else 50
    );
    memoryMax = lib.mkDefault (
      if compressedSwap
      then null
      else 8 * 1024 * 1024 * 1024
    );
    priority = lib.mkDefault 100;
  };
  services.zram-generator.settings.zram0.options = lib.mkIf config.zramSwap.enable (lib.mkDefault "discard=pages");

  # zswap in front of swap-on-zram just double-compresses pages and breaks
  # zramctl accounting. Boot-only, so flipping it on by hand for an experiment
  # sticks until reboot.
  boot.kernelParams = ["zswap.enabled=0"];

  boot.kernel.sysctl = {
    # Solve common flakiness with SSH (MTU discovery on flaky links).
    "net.ipv4.tcp_mtu_probing" = lib.mkDefault 1;

    # BBR estimates bottleneck bandwidth and minimum RTT and paces to them,
    # where cubic keeps pushing until packets drop. That cuts queueing latency
    # (bufferbloat) on fast links. fq is the qdisc BBR is built to pace through.
    "net.core.default_qdisc" = lib.mkDefault "fq";
    "net.ipv4.tcp_congestion_control" = lib.mkDefault "bbr";

    # Prefer reclaiming clean page cache (local AI model weights, build
    # artifacts) to swapping out live desktop pages. 1, not 0, still swaps to
    # zram once physical RAM is full. On 16 GiB or less, 100 compresses cold
    # app.slice pages into zram, where session.slice stays in RAM
    # (install/hardware/low-memory.sh).
    "vm.swappiness" = lib.mkDefault (
      if compressedSwap
      then 100
      else 1
    );
    "vm.page-cluster" = lib.mkDefault 0;
    "vm.watermark_boost_factor" = lib.mkDefault 0;
    "vm.watermark_scale_factor" = lib.mkDefault 125;
    "vm.dirty_background_bytes" = lib.mkDefault 67108864;
    "vm.dirty_bytes" = lib.mkDefault 268435456;
    "vm.dirty_writeback_centisecs" = lib.mkDefault 1500;

    # quattro etc/sysctl.d/90-omarchy-arp.conf. Answer ARP only for the
    # interface's own address, and announce from it. With a dock's Ethernet and
    # Wi-Fi on the same network, the kernel default lets each answer for the
    # other's address. Wi-Fi then claims the wired address while NetworkManager
    # still checks it for conflicts, so NetworkManager takes the wired routes
    # down and traffic stays on Wi-Fi.
    "net.ipv4.conf.all.arp_ignore" = lib.mkDefault 1;
    "net.ipv4.conf.default.arp_ignore" = lib.mkDefault 1;
    "net.ipv4.conf.all.arp_announce" = lib.mkDefault 2;
    "net.ipv4.conf.default.arp_announce" = lib.mkDefault 2;

    # quattro etc/sysctl.d/99-omarchy-desktop.conf. No split-lock sleep
    # penalty for games, Wine and JITs. vmstat counters every 10s. Warm TCP
    # connections skip slow start after idle, the unsent TCP queue stays at
    # 128 KiB, and UDP/QUIC socket buffers go up to 16 MiB.
    "kernel.split_lock_mitigate" = lib.mkDefault 0;
    "vm.stat_interval" = lib.mkDefault 10;
    "net.ipv4.tcp_slow_start_after_idle" = lib.mkDefault 0;
    "net.ipv4.tcp_notsent_lowat" = lib.mkDefault 131072;
    "net.core.rmem_max" = lib.mkDefault 16777216;
    "net.core.wmem_max" = lib.mkDefault 16777216;
    "net.ipv4.tcp_wmem" = lib.mkDefault "4096 16384 16777216";

    # quattro etc/sysctl.d/99-omarchy-nmi-watchdog.conf. No periodic NMI
    # interrupts. The soft-lockup watchdog stays on.
    "kernel.nmi_watchdog" = lib.mkDefault 0;
  };

  # omarchy-system-sleep-lock holds a delay inhibitor so the session locks
  # before suspend. Five seconds is not enough when closing the lid also
  # reconfigures displays, because Quickshell waits for the screen set to settle.
  # Written as the upstream drop-in rather than services.logind.settings, which
  # only exists on recent nixpkgs.
  environment.etc."systemd/logind.conf.d/20-inhibit-delay.conf".text = ''
    [Login]
    InhibitDelayMaxSec=15
  '';

  # An OOM daemon between "memory is tight" and "processes die at random".
  # systemd-oomd keys on PSI stall time, so it acts while the machine is still
  # thrashing instead of after an allocation already failed. 60% of a
  # ten-second window spent stalled on reclaim, held for 10s, means the desktop
  # is thrashing and losing one app is the cheaper outcome.
  # (quattro etc/systemd/oomd.conf.d/10-omarchy.conf)
  systemd.oomd = {
    enable = lib.mkDefault true;
    settings.OOM = {
      DefaultMemoryPressureDurationSec = "10s";
      DefaultMemoryPressureLimit = "60%";
    };
    # Which cgroups are eligible is set on app.slice in the user manager (below),
    # so the compositor — which runs in session.slice — is structurally
    # ineligible: oomd takes the browser or terminal that caused the pressure and
    # the session survives to show the notification. NixOS' own enableUserSlices
    # would put the whole user slice, compositor included, back in the pool.
    enableRootSlice = false;
    enableSystemSlice = false;
    enableUserSlices = false;
  };

  # quattro default/systemd/user/app.slice.d/10-oomd.conf. Pressure is the
  # only trigger. A swap kill takes the app that holds the most swap, and that
  # is the idle browser with swapped-out cold tabs, not the app that eats
  # memory. When memory runs out first, the kernel OOM killer acts instead.
  systemd.user.slices."app" = {
    overrideStrategy = "asDropin";
    sliceConfig.ManagedOOMMemoryPressure = "kill";
  };

  # Kyber keeps reads in their own queue and throttles the depth it submits to
  # hold a 2ms read latency target, so interactive reads keep flowing while a
  # large build, copy, or package upgrade floods slower SATA, MMC, or virtual
  # disks with writes. NVMe drives keep the kernel default: Kyber throttles
  # parallel NVMe queue depth and cuts throughput. Whole disks only: partitions
  # have no scheduler of their own, and zram is memory with nothing to schedule.
  # (quattro etc/udev/rules.d/60-omarchy-io-scheduler.rules)
  #
  # ntsync is quattro install/config/ntsync.sh: Proton and Wine use native NT
  # synchronization instead of fsync/esync.
  boot.kernelModules = ["kyber-iosched" "ntsync"];
  services.udev.extraRules = ''
    ACTION=="add|change", SUBSYSTEM=="block", ENV{DEVTYPE}=="disk", KERNEL=="sd*|mmcblk*|vd*", ATTR{queue/scheduler}="kyber"

    # quattro etc/udev/rules.d/71-omarchy-accel-uaccess.rules. The logged-in
    # local user gets DRM accelerator devices such as the Intel NPU.
    SUBSYSTEM=="accel", KERNEL=="accel*", TAG+="uaccess"

    # quattro etc/udev/rules.d/99-omarchy-wifi-powersave.rules. Re-evaluate
    # Wi-Fi power save on verified radios when AC power comes or goes.
    ACTION=="change", SUBSYSTEM=="power_supply", ATTR{type}=="Mains|USB*", RUN+="${pkgs.systemd}/bin/systemd-run --no-block --collect ${wifiPowersave} auto"
  '';

  # quattro etc/udev/rules.d/60-omarchy-nvme-tuning.rules. Cap the NVMe APST
  # exit latency at 15ms instead of the 100ms kernel default: PS3 stays
  # allowed, the 50-100ms PS4 wake stalls do not. A value the user set is left
  # alone. s2idle sleep power does not change.
  services.udev.packages = [
    (pkgs.writeTextDir "lib/udev/rules.d/60-omarchy-nvme-tuning.rules" ''
      ACTION=="add|change", SUBSYSTEM=="nvme", KERNEL=="nvme[0-9]*", TEST=="power/pm_qos_latency_tolerance_us", ATTR{power/pm_qos_latency_tolerance_us}=="100000", ATTR{power/pm_qos_latency_tolerance_us}="15000"
    '')
  ];

  # quattro etc/tmpfiles.d/omarchy-{thp,intel-hwp-boost,power-profiles}.conf.
  # Transparent huge pages only for processes that ask (madvise). Their faults
  # fall back to base pages while kswapd and kcompactd compact in the
  # background, and khugepaged does no compaction. Intel HWP boosts the clock on I/O wakeups. Both are
  # boot-only, so a manual change stays until reboot. power-profiles-daemon
  # keeps balanced on balance_performance on battery: Omarchy switches the
  # profiles itself.
  systemd.tmpfiles.rules = [
    "w! /sys/kernel/mm/transparent_hugepage/enabled - - - - madvise"
    "w! /sys/kernel/mm/transparent_hugepage/defrag - - - - defer"
    "w! /sys/kernel/mm/transparent_hugepage/khugepaged/defrag - - - - 0"
    "w! /sys/devices/system/cpu/intel_pstate/hwp_dynamic_boost - - - - 1"
    "d /var/lib/power-profiles-daemon 0755 root root -"
    "f /var/lib/power-profiles-daemon/state.ini 0644 root root - [State]\\nbattery_aware=false\\n"
  ];

  # quattro etc/systemd/journald.conf.d/10-omarchy.conf. A bounded journal keeps
  # journalctl watchers like omarchy-crash-watch from mapping hundreds of
  # megabytes into RAM.
  services.journald.settings.Journal = {
    SystemMaxUse = "100M";
    RuntimeMaxUse = "32M";
  };

  # quattro etc/systemd/logind.conf.d/30-lid-external-power.conf. A closed lid
  # on external power is a docked laptop. logind's own docked check fails each
  # time the display re-enumerates, and the machine suspends mid-use. On power,
  # omarchy-system-lid-close still locks when no external display is attached.
  environment.etc."systemd/logind.conf.d/30-lid-external-power.conf".text = ''
    [Login]
    HandleLidSwitchExternalPower=ignore
  '';

  # quattro etc/systemd/user.conf.d/10-faster-shutdown.conf. A process that
  # ignores SIGTERM cannot hold up the session stop past 2s.
  systemd.user.settings.Manager.DefaultTimeoutStopSec = "2s";

  # quattro etc/systemd/system/{user.slice,user-.slice,user@.service}.d and
  # etc/systemd/user/session.slice.d. memory.min is delegated down to
  # session.slice, which keeps the compositor, shell and audio out of swap with
  # a higher CPU weight. It is hard protection: soft MemoryLow gives way when
  # app.slice has used all other memory, and the compositor then stalls on its
  # own page faults. app.slice stays the only systemd-oomd candidate.
  # install/hardware/low-memory.sh: the 1G floor is sized for 8 GiB. On less,
  # it is an eighth of RAM, so the session is not the OOM victim.
  systemd.slices."user".sliceConfig.MemoryMin = memoryFloor;
  systemd.slices."user-".sliceConfig.MemoryMin = memoryFloor;
  systemd.services."user@" = {
    overrideStrategy = "asDropin";
    wants = ["omarchy-high-memory.service"];
    after = ["omarchy-high-memory.service"];
    serviceConfig.MemoryMin = memoryFloor;
  };
  systemd.user.slices."session" = {
    overrideStrategy = "asDropin";
    sliceConfig = {
      MemorySwapMax = 0;
      MemoryMin = memoryFloor;
      CPUWeight = 500;
    };
  };

  # quattro default/systemd/system/omarchy-high-memory.service. On hosts with
  # 56 GiB or more, app-graphical.slice gets a MemoryMax that leaves 11 GiB
  # outside it. bin/omarchy-apply-high-memory writes the drop-in to /run. The
  # unit runs the vendored script from the store, because no user's
  # $OMARCHY_PATH exists at boot.
  systemd.services.omarchy-high-memory = {
    description = "Cap app-graphical.slice MemoryMax on >=56 GiB hosts (64 GiB+ RAM)";
    unitConfig.ConditionMemory = ">=56G";
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.bash}/bin/bash ${../../bin/omarchy-apply-high-memory}";
    };
    path = [pkgs.coreutils pkgs.gawk];
  };

  # quattro etc/systemd/user/app-models.slice and the
  # omarchy-agent-local-model-.service.d drop-in. Local AI model containers run
  # at a low CPU weight and are killed first, so browsers and terminals stay
  # responsive under full model load.
  systemd.user.slices."app-models" = {
    description = "Omarchy Local AI Models Slice";
    before = ["slices.target"];
    sliceConfig.CPUWeight = 20;
  };
  systemd.user.services."omarchy-agent-local-model-" = {
    overrideStrategy = "asDropin";
    serviceConfig = {
      Slice = "app-models.slice";
      Nice = 10;
      IOSchedulingClass = "best-effort";
      IOSchedulingPriority = 7;
      OOMScoreAdjust = 500;
    };
  };

  # quattro etc/systemd/system/thermald.service.d/10-omarchy.conf. thermald
  # exits at once on ThinkPads with Lenovo DYTC thermal management.
  systemd.services.thermald.unitConfig.ConditionPathExists = lib.mkIf config.services.thermald.enable "!/sys/devices/platform/thinkpad_acpi/dytc_lapmode";

  # Start every Wi-Fi connection with power save off, so desktops, laptops on
  # AC, and broken firmware (Intel BE200/BE201/BE211, Qualcomm QCC2072) never
  # get idle-link latency spikes, silent TX stalls or link drops. On battery,
  # omarchy-network-wifi-powersave turns power save on for verified radios.
  networking.networkmanager.settings.connection = {
    "wifi.powersave" = 2;
  };

  # etc/sudoers.d/omarchy-network-speedtest. A speed test first aborts the
  # multi-band scan that the network panel starts, and that needs
  # CAP_NET_ADMIN. Only `iw dev <iface> scan abort` is passwordless.
  security.sudo.extraConfig = ''
    %wheel ALL=(root) NOPASSWD: /run/current-system/sw/bin/iw ^dev [A-Za-z0-9_][A-Za-z0-9_.-]* scan abort$
  '';

  networking.networkmanager.dispatcherScripts = [
    {
      # 90-omarchy-wifi-powersave: re-apply battery-only power save after a
      # wireless connection comes up.
      source = pkgs.writeShellScript "90-omarchy-wifi-powersave" ''
        iface=''${1:-}
        action=''${2:-}
        [[ $action == "up" && -n $iface && -d /sys/class/net/$iface/wireless ]] || exit 0
        exec ${wifiPowersave} auto "$iface"
      '';
    }
    {
      # 90-omarchy-resync-time: timesyncd learns about network changes only
      # from systemd-networkd. Resync as soon as a connection with a gateway
      # comes up, so a clock that is wrong after a resume does not stay wrong
      # until the next poll.
      source = pkgs.writeScript "90-omarchy-resync-time" (
        builtins.replaceStrings
        ["#!/bin/bash\n" "systemctl --no-block"]
        ["#!${pkgs.bash}/bin/bash\nPATH=${pkgs.coreutils}/bin:$PATH\n" "${pkgs.systemd}/bin/systemctl --no-block"]
        (builtins.readFile ../../etc/NetworkManager/dispatcher.d/90-omarchy-resync-time)
      );
    }
  ];
}
