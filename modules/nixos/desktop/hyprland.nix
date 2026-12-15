{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.desktop.hyprland;
in
{
  options.my.desktop.hyprland.enable =
    lib.mkEnableOption "Hyprland (system side; user config lives in modules/home)";

  # Which desktop shell runs on top of Hyprland (read by the home modules):
  #   caelestia: Caelestia (Quickshell) does bar, launcher, notifications, OSD,
  #              lock screen, idle and wallpaper
  #   noctalia:  Noctalia, the same set of jobs
  options.my.desktop.hyprland.shell = lib.mkOption {
    type = lib.types.enum [
      "caelestia"
      "noctalia"
    ];
    default = "caelestia";
  };

  # Weak GPUs (laptop iGPU on a 4K panel): skip blur, shadows and inactive-window
  # dimming/transparency, which are redrawn on every frame
  options.my.desktop.hyprland.lightEffects =
    lib.mkEnableOption "light Hyprland effects for weak GPUs";

  # Host-level monitor layout, rendered into hyprland.lua by the home module
  options.my.monitors = lib.mkOption {
    type = lib.types.listOf (
      lib.types.submodule {
        options = {
          output = lib.mkOption { type = lib.types.str; };
          mode = lib.mkOption {
            type = lib.types.str;
            default = "preferred";
          };
          position = lib.mkOption {
            type = lib.types.str;
            default = "auto";
          };
          scale = lib.mkOption {
            type = lib.types.either lib.types.int lib.types.float;
            default = 1;
          };
          bitdepth = lib.mkOption {
            type = lib.types.int;
            default = 8;
          };
          vrr = lib.mkOption {
            type = lib.types.int;
            default = 0;
          };
        };
      }
    );
    default = [ ];
  };

  config = lib.mkIf cfg.enable {
    programs.hyprland = {
      enable = true;
      xwayland.enable = true;
    };

    xdg.portal = {
      enable = true;
      extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
    };

    environment.sessionVariables.NIXOS_OZONE_WL = "1";

    security.polkit.enable = true;

    services.upower.enable = true;
    services.power-profiles-daemon.enable = true;
    services.gvfs.enable = true; # trash, mtp, smb in nautilus
    services.udisks2.enable = true;
    services.gnome.gnome-keyring.enable = true;
    # The keyring's window: saved passwords, SSH keys, changing the keyring password
    programs.seahorse.enable = true;
    # gcr-ssh-agent (on with the keyring) only tells systemd's user environment where
    # it is; Hyprland, and every terminal started from it, never heard. Export it at
    # login (also for SSH logins), unless an agent is already set (ssh -A).
    environment.extraInit = ''
      if [ -z "''${SSH_AUTH_SOCK:-}" ] && [ -n "''${XDG_RUNTIME_DIR:-}" ]; then
        export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/gcr/ssh"
      fi
    '';
    programs.dconf.enable = true;

    environment.systemPackages = with pkgs; [
      nautilus
      wl-clipboard
      libnotify
      playerctl
      brightnessctl
      xdg-utils
      libsecret # secret-tool: the keyring from the shell and scripts
    ];
  };
}
