{
  config,
  lib,
  pkgs,
  ...
}: let
  # Upstream default/chromium/policies/omarchy.json, which
  # install/helpers/browser-policy.sh installs in each managed policy dir.
  # Links reach the browser through omarchy-browser.desktop, so the browser
  # never sees itself as the default. Hide its check and its button to become
  # one, which would rewrite mimeapps.list behind Omarchy's back. 4.6 also
  # turns off metrics, the Privacy Sandbox prompts and promotional tabs.
  omarchyPolicy = ../../default/chromium/policies/omarchy.json;

  # default/chromium/policies/omarchy-recommended.json, in the recommended dir
  # beside managed: start on the New Tab page, editable in Settings.
  recommendedPolicy = ../../default/chromium/policies/omarchy-recommended.json;
  lowMemoryPolicy = ../../default/chromium/policies/omarchy-low-memory.json;

  # Google Chrome ignores --load-extension, so 4.6 force-installs the bundled
  # extensions from signed CRXs through its managed policy
  # (default/chromium/policies/chrome-extensions.json). The policy and the update
  # manifest name /usr/share/omarchy, so this build points them into the store.
  crx = pkgs.runCommand "omarchy-chrome-crx" {} ''
    mkdir -p $out
    cp ${../../default/chromium/crx}/*.crx $out/
    sed "s|file:///usr/share/omarchy/default/chromium/crx|file://$out|" \
      ${../../default/chromium/crx/updates.xml} > $out/updates.xml
    sed "s|file:///usr/share/omarchy/default/chromium/crx|file://$out|" \
      ${../../default/chromium/policies/chrome-extensions.json} > $out/omarchy-extensions.json
  '';
in {
  # Create policy directories for browser theme management
  # These directories allow runtime theme color changes for Chromium and Brave
  systemd.tmpfiles.rules = [
    "d /etc/chromium/policies/managed 0777 root root -"
    "d /etc/brave/policies/managed 0777 root root -"
    "d /etc/opt/chrome/policies/managed 0777 root root -"

    # etc/tmpfiles.d/omarchy-chromium.conf: systemd-tmpfiles-clean must not
    # delete the browser's singleton directories in /tmp. Without
    # SingletonCookie a second browser process starts and loses the saved
    # passwords.
    "x /tmp/org.chromium.Chromium.*"
    "x /tmp/.com.google.Chrome.*"
    "x /tmp/com.google.Chrome.*"
  ];

  environment.etc =
    {
      "chromium/policies/managed/omarchy.json".source = omarchyPolicy;
      "brave/policies/managed/omarchy.json".source = omarchyPolicy;
      "opt/chrome/policies/managed/omarchy.json".source = omarchyPolicy;
      "opt/chrome/policies/managed/omarchy-extensions.json".source = "${crx}/omarchy-extensions.json";

      "chromium/policies/recommended/omarchy.json".source = recommendedPolicy;
      "brave/policies/recommended/omarchy.json".source = recommendedPolicy;
      "opt/chrome/policies/recommended/omarchy.json".source = recommendedPolicy;
    }
    # install/helpers/browser-policy.sh: on 8 GiB or less, Memory Saver is on in
    # Balanced mode. Chromium accepts these two keys only as managed policy.
    // lib.optionalAttrs config.omarchy.low_memory.enable {
      "chromium/policies/managed/omarchy-low-memory.json".source = lowMemoryPolicy;
      "brave/policies/managed/omarchy-low-memory.json".source = lowMemoryPolicy;
      "opt/chrome/policies/managed/omarchy-low-memory.json".source = lowMemoryPolicy;
    };
}
