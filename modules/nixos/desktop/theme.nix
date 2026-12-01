{ config, lib, pkgs, ... }:
let
  cfg = config.my.desktop.theme;
in
{
  options.my.desktop.theme = {
    enable = lib.mkEnableOption "system-wide theming with stylix";
    scheme = lib.mkOption {
      type = lib.types.str;
      default = "catppuccin-mocha";
      description = "A base16 scheme name from pkgs.base16-schemes.";
    };
    wallpaper = lib.mkOption {
      type = lib.types.path;
      default = ../../../assets/wallpaper.png;
    };
  };

  config = lib.mkIf cfg.enable {
    stylix = {
      enable = true;
      enableReleaseChecks = false; # stylix master on a stable nixpkgs
      polarity = "dark";
      base16Scheme = "${pkgs.base16-schemes}/share/themes/${cfg.scheme}.yaml";
      image = cfg.wallpaper;

      cursor = {
        package = pkgs.bibata-cursors;
        name = "Bibata-Modern-Ice";
        size = 24;
      };

      fonts = {
        monospace = {
          package = pkgs.nerd-fonts.jetbrains-mono;
          name = "JetBrainsMono Nerd Font";
        };
        sansSerif = {
          package = pkgs.inter;
          name = "Inter";
        };
        serif = config.stylix.fonts.sansSerif;
        emoji = {
          package = pkgs.noto-fonts-color-emoji;
          name = "Noto Color Emoji";
        };
        sizes = {
          terminal = 12;
          applications = 11;
          desktop = 11;
        };
      };

      opacity.terminal = 0.95;
    };
  };
}
