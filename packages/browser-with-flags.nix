{
  pkgs,
  lib,
  package,
  exes,
  flagsFile,
}:
# Arch's chromium, google-chrome and brave-bin launchers read the user's
# <browser>-flags.conf and add its switches to each launch. Omarchy puts its
# browser flags there (config/chromium-flags.conf). The nixpkgs wrappers do not
# read the file, so this wrapper does it, the same way for each browser.
pkgs.symlinkJoin {
  name = "${package.pname or package.name}-with-flags-${package.version or ""}";
  paths = [package];
  passthru = (package.passthru or {}) // {unwrapped = package;};
  meta = package.meta or {};
  postBuild = ''
    ${lib.concatMapStrings (exe: ''
          rm $out/bin/${exe}
          cat > $out/bin/${exe} <<'EOF'
        #!${pkgs.bash}/bin/bash
        # Each line splits into switches. A '#' starts a comment to the end of the line.
        flags=()
        for file in /etc/${flagsFile} "''${XDG_CONFIG_HOME:-$HOME/.config}/${flagsFile}"; do
          [[ -r $file ]] || continue
          while IFS= read -r line || [[ -n $line ]]; do
            read -ra words <<<"''${line%%#*}"
            flags+=("''${words[@]}")
          done <"$file"
        done
        exec ${package}/bin/${exe} "''${flags[@]}" "$@"
        EOF
          chmod +x $out/bin/${exe}
      '')
      exes}

    # The desktop entries of some browsers start the unwrapped binary by its
    # store path. Start the browser by name, so the entry runs this wrapper.
    # The chromium wrapper links share/applications as one directory, so make
    # it a directory of this package before its entries change.
    if [ -L $out/share/applications ]; then
      entries=$(readlink -f $out/share/applications)
      rm $out/share/applications
      mkdir $out/share/applications
      ln -s $entries/* $out/share/applications/
    fi
    if [ -d $out/share/applications ]; then
      for entry in $out/share/applications/*.desktop; do
        target=$(readlink -f "$entry")
        rm "$entry"
        sed "s|${package}/bin/||g" "$target" > "$entry"
      done
    fi
  '';
}
