{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  makeWrapper,
}:
# Microsoft publishes playwright-cli only to npm, and the npm tarball has no
# lockfile. The GitHub tag has the same package with its lockfile. nixpkgs does
# not have playwright-cli. It drives the installed Chrome or Chromium rather
# than a browser that Playwright downloads.
buildNpmPackage (finalAttrs: {
  pname = "playwright-cli";
  version = "0.1.25";

  src = fetchFromGitHub {
    owner = "microsoft";
    repo = "playwright-cli";
    tag = "v${finalAttrs.version}";
    hash = "sha256-WCtATa/1WKl7XJxvgrbgslKdH0vh4Bf/p6VX3nGC9rQ=";
  };

  npmDepsHash = "sha256-sewzAMYMgoJTIwK/Jlejhlxh3dyozlAzfD2czioCWAo=";

  dontNpmBuild = true;

  # Keep Playwright from downloading browsers.
  npmRebuildFlags = ["--ignore-scripts"];
  env.PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD = "1";

  nativeBuildInputs = [makeWrapper];

  # With no browser chosen by --browser, a config file or the environment,
  # Playwright runs Chrome from /opt/google/chrome. The PKGBUILD runs
  # /usr/bin/chromium when that Chrome is missing. NixOS has neither path, so
  # this looks for google-chrome-stable and then chromium on PATH.
  postInstall = ''
    core=$out/lib/node_modules/@playwright/cli/node_modules/playwright-core
    default='browser.launchOptions.channel = "chrome";'
    fallback='if (browser.launchOptions.executablePath === void 0 && !require("fs").existsSync("/opt/google/chrome/chrome") && (browser.launchOptions.executablePath = ["google-chrome-stable", "chromium"].flatMap((b) => (process.env.PATH || "").split(":").filter(Boolean).map((d) => require("path").join(d, b))).find((p) => require("fs").existsSync(p))) !== void 0) ; else '
    if (( $(grep -cF "$default" "$core/lib/coreBundle.js") != 1 )); then
      echo "Expected one default Chrome channel in playwright-core's coreBundle.js" >&2
      exit 1
    fi
    substituteInPlace "$core/lib/coreBundle.js" --replace-fail "$default" "$fallback$default"

    install -Dm644 LICENSE "$core/NOTICE" "$core/ThirdPartyNotices.txt" \
      -t $out/share/licenses/playwright-cli/
  '';

  # Nix updates this install, so the daily npm check for a newer release would
  # only point at an `npm install -g` that cannot replace it.
  postFixup = ''
    wrapProgram $out/bin/playwright-cli --set NO_UPDATE_NOTIFIER 1
  '';

  meta = {
    description = "Browser automation CLI for coding agents, from Microsoft's Playwright";
    homepage = "https://github.com/microsoft/playwright-cli";
    license = lib.licenses.asl20;
    mainProgram = "playwright-cli";
    platforms = lib.platforms.linux;
  };
})
