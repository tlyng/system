{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.desktop.sddm;
  inherit (config.stylix) cursor;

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
        wayland.enable = true;
        package = pkgs.kdePackages.sddm;
        theme = "sddm-astronaut-theme";
        # Qt modules the theme needs (svg, video backgrounds, on-screen keyboard)
        extraPackages = theme.propagatedBuildInputs;
        # The greeter has no cursor theme of its own (stylix sets one for the user
        # session only), and without one the pointer is invisible
        settings.Theme = {
          CursorTheme = cursor.name;
          CursorSize = cursor.size;
        };
      };
    };

    environment.systemPackages = [
      theme
      cursor.package
    ];
  };
}
