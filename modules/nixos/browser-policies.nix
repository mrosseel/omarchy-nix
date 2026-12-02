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

  # Google Chrome ignores --load-extension, so 4.6 force-installs the bundled
  # extensions from signed CRXs through its managed policy. The update manifest
  # and the policy name the Arch path, so this build points them into the store.
  # Nix deviation: only Copy URL and WhatsApp Slim, the two extensions the
  # Chromium flags load here. The yt-dlp extension's native host is not ported.
  crx = pkgs.runCommand "omarchy-chrome-crx" {} ''
    mkdir -p $out
    cp ${../../default/chromium/crx/copy-url.crx} $out/copy-url.crx
    cp ${../../default/chromium/crx/whatsapp-slim.crx} $out/whatsapp-slim.crx
    grep -v yt-dlp ${../../default/chromium/crx/updates.xml} \
      | sed "s|file:///usr/share/omarchy/default/chromium/crx|file://$out|" > $out/updates.xml
  '';
  chromeExtensions = builtins.toJSON {
    ExtensionSettings = lib.genAttrs ["aakndbfnmnahdggmjaipjfobeemaelkm" "ppllkecbgalineleahcmmfjonkfjhhpc"] (_: {
      installation_mode = "force_installed";
      update_url = "file://${crx}/updates.xml";
    });
  };
in {
  # Create policy directories for browser theme management
  # These directories allow runtime theme color changes for Chromium and Brave
  systemd.tmpfiles.rules = [
    "d /etc/chromium/policies/managed 0777 root root -"
    "d /etc/brave/policies/managed 0777 root root -"
    "d /etc/opt/chrome/policies/managed 0777 root root -"
  ];

  environment.etc = {
    "chromium/policies/managed/omarchy.json".source = omarchyPolicy;
    "brave/policies/managed/omarchy.json".source = omarchyPolicy;
    "opt/chrome/policies/managed/omarchy.json".source = omarchyPolicy;
    "opt/chrome/policies/managed/omarchy-extensions.json".text = chromeExtensions;

    "chromium/policies/recommended/omarchy.json".source = recommendedPolicy;
    "brave/policies/recommended/omarchy.json".source = recommendedPolicy;
    "opt/chrome/policies/recommended/omarchy.json".source = recommendedPolicy;
  };
}
