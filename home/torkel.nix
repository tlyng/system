{ osConfig, ... }:
let
  desktop = osConfig.my.desktop.hyprland.enable;
  dev = osConfig.my.profiles.development.enable;
in
{
  my = {
    shell.enable = true;
    cli.enable = true;
    git.enable = true;
    editors.enable = true;

    languages = {
      go.enable = dev;
      rust.enable = dev;
      zig.enable = dev;
      odin.enable = dev;
      c.enable = dev;
      python.enable = dev;
      typescript.enable = dev;
      lua.enable = dev;
      cue.enable = dev;
      kcl.enable = dev;
    };

    terminal.enable = desktop;
    hyprland.enable = desktop;
    waybar.enable = desktop;
    walker.enable = desktop;
    notifications.enable = desktop;
    lock.enable = desktop;
    desktopExtras.enable = desktop;
  };

  home.stateVersion = osConfig.system.stateVersion;
}
