# Games: Flatpak + Flathub, and games installed from there (system-wide, for every
# user). Default: Sober, the Roblox client for Linux.
#
# On PRIME-offload laptops (my.hardware.nvidia.prime.offload) the games get
# Flatpak overrides that make them render on the NVIDIA GPU, so they run on the
# dGPU however they are launched (app launcher, `flatpak run`).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.profiles.games;
  flatpak = lib.getExe config.services.flatpak.package;
  offload = config.my.hardware.nvidia.enable && config.my.hardware.nvidia.prime.offload;

  # What nixpkgs' nvidia-offload sets (OpenGL via GLX/EGL and Vulkan)
  offloadEnv = {
    __NV_PRIME_RENDER_OFFLOAD = "1";
    __NV_PRIME_RENDER_OFFLOAD_PROVIDER = "NVIDIA-G0";
    __GLX_VENDOR_LIBRARY_NAME = "nvidia";
    __VK_LAYER_NV_optimus = "NVIDIA_only";
  };
in
{
  options.my.profiles.games = {
    enable = lib.mkEnableOption "games (Flatpak/Flathub)";
    flatpaks = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "org.vinegarhq.Sober" ];
      description = "Flathub app IDs installed system-wide (removing one here doesn't uninstall it).";
    };
  };

  config = lib.mkIf cfg.enable {
    services.flatpak.enable = true;

    # Install/update the apps from Flathub: at boot and weekly. `flatpak update` also
    # pulls the NVIDIA GL runtime extension matching the host driver.
    systemd.services.flatpak-games = {
      description = "Install and update games from Flathub";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      startAt = "weekly";
      serviceConfig = {
        Type = "oneshot";
        # Wi-Fi may not be up yet at boot
        Restart = "on-failure";
        RestartSec = 120;
      };
      script = ''
        ${flatpak} remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
        ${flatpak} install --system --noninteractive -y flathub ${lib.escapeShellArgs cfg.flatpaks}
        ${flatpak} update --system --noninteractive -y
      ''
      + lib.optionalString offload (
        lib.concatMapStrings (app: ''
          ${flatpak} override --system ${
            lib.concatStringsSep " " (lib.mapAttrsToList (k: v: "--env=${k}=${v}") offloadEnv)
          } ${app}
        '') cfg.flatpaks
      );
    };
  };
}
