{...}: {
  programs.zsh = {
    enable = true;
    autosuggestion.enable = true;
    initContent = ''
      # Source the Omarchy shell functions (tdl, tdlm, tsl, ...).
      # Alias expansion is off during the load. Without this, a function
      # with the same name as an alias (ga, gd from the git plugin) is a
      # parse error and the rest of that file does not load.
      () {
        setopt local_options no_aliases
        local fn
        for fn in ~/.local/share/omarchy/default/bash/fns/*; do
          [[ -f "$fn" ]] && source "$fn"
        done
      }
    '';
    zplug = {
      enable = true;
      plugins = [
        {
          name = "plugins/git";
          tags = [from:oh-my-zsh];
        }
        {
          name = "fdellwing/zsh-bat";
          tags = [as:command];
        }
      ];
    };
  };
}
