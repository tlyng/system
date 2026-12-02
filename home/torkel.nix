{ osConfig, ... }:
let
  desktop = osConfig.my.desktop.hyprland.enable;
  # Desktop shell: everything Caelestia/Noctalia replace is only on with the classic one
  classic = desktop && osConfig.my.desktop.hyprland.shell == "classic";
  caelestia = desktop && osConfig.my.desktop.hyprland.shell == "caelestia";
  noctalia = desktop && osConfig.my.desktop.hyprland.shell == "noctalia";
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
    waybar.enable = classic;
    walker.enable = classic;
    notifications.enable = classic;
    lock.enable = classic;
    caelestia.enable = caelestia;
    noctalia.enable = noctalia;
    desktopExtras.enable = desktop; # its wallpaper part only with the classic shell
  };

  home.stateVersion = osConfig.system.stateVersion;
}
