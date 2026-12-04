{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.cli;
in
{
  options.my.cli.enable = lib.mkEnableOption "modern terminal tools";

  config = lib.mkIf cfg.enable {
    programs.bat.enable = true;
    # Only --icons applies to every eza call; --git and --group-directories-first
    # are per alias (shell/zsh.nix)
    programs.eza = {
      enable = true;
      icons = "auto";
    };
    programs.fd.enable = true;
    programs.ripgrep.enable = true;
    programs.btop.enable = true;
    programs.yazi = {
      enable = true;
      shellWrapperName = "y";
    };
    programs.tealdeer = {
      enable = true;
      settings.updates.auto_update = true;
    };
    programs.fastfetch.enable = true;
    programs.jq.enable = true;

    programs.tmux = {
      enable = true;
      prefix = "C-a";
      mouse = true;
      keyMode = "vi";
      baseIndex = 1;
      escapeTime = 0;
      terminal = "tmux-256color";
    };
    programs.zellij.enable = true;

    home.packages = with pkgs; [
      dust
      duf
      sd
      procs
      hyperfine
      choose
      xh
      glow
      ncdu
      tokei
      wget
      unzip
      p7zip
      file
      tree
      spotify-player
    ];
  };
}
