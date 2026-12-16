{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.desktop.sddm;

  theme = pkgs.sddm-astronaut.override {
    embeddedTheme = cfg.theme;
  };
in
{
  options.my.desktop.sddm = {
    enable = lib.mkEnableOption "SDDM with the astronaut theme";
    theme = lib.mkOption {
      type = lib.types.enum [
        "astronaut"
        "black_hole"
        "cyberpunk"
        "hyprland_kath" # animated
        "jake_the_dog" # animated
        "japanese_aesthetic"
        "pixel_sakura" # animated
        "pixel_sakura_static"
        "post-apocalyptic_hacker"
        "purple_leaves"
      ];
      default = "black_hole";
      description = "sddm-astronaut variant, see https://github.com/Keyitdev/sddm-astronaut-theme";
    };
  };

  config = lib.mkIf cfg.enable {
    services.displayManager = {
      defaultSession = "hyprland";
      sddm = {
        enable = true;
        wayland = {
          enable = true;
          # The default, Weston, never draws the pointer on NVIDIA (the mouse works,
          # the cursor is invisible); KWin does
          compositor = "kwin";
        };
        package = pkgs.kdePackages.sddm;
        theme = "sddm-astronaut-theme";
        # Qt modules the theme needs (svg, video backgrounds, on-screen keyboard)
        extraPackages = theme.propagatedBuildInputs;
      };
    };

    environment.systemPackages = [ theme ];
  };
}
