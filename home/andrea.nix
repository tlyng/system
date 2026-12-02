# Andrea's home: the same desktop as Torkel's, without his developer setup
# (LazyVim from the repo checkout, language toolchains, git identity).
{ osConfig, ... }:
let
  desktop = osConfig.my.desktop.hyprland.enable;
  classic = desktop && osConfig.my.desktop.hyprland.shell == "classic";
  caelestia = desktop && osConfig.my.desktop.hyprland.shell == "caelestia";
in
{
  my = {
    shell.enable = true;
    cli.enable = true;

    terminal.enable = desktop;
    hyprland.enable = desktop;
    waybar.enable = classic;
    walker.enable = classic;
    notifications.enable = classic;
    lock.enable = classic;
    caelestia.enable = caelestia;
    desktopExtras.enable = desktop;
  };

  home.stateVersion = osConfig.system.stateVersion;
}
