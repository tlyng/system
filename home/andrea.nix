# Andrea's home: the same desktop as Torkel's, without his developer setup
# (LazyVim from the repo checkout, language toolchains, git identity).
{ osConfig, ... }:
let
  desktop = osConfig.my.desktop.hyprland.enable;
in
{
  my = {
    shell.enable = true;
    cli.enable = true;

    terminal.enable = desktop;
    hyprland.enable = desktop;
    desktopExtras.enable = desktop;
  };

  home.stateVersion = osConfig.system.stateVersion;
}
