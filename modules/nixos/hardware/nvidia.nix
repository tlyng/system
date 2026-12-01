{ config, lib, pkgs, ... }:
let
  cfg = config.my.hardware.nvidia;
in
{
  options.my.hardware.nvidia = {
    enable = lib.mkEnableOption "NVIDIA GPU (Wayland-ready)";
    open = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Open kernel module. Turing (RTX 20xx) and newer only; Pascal (GTX 10xx) needs false.";
    };
    package = lib.mkOption {
      type = lib.types.package;
      default = config.boot.kernelPackages.nvidiaPackages.stable;
      defaultText = lib.literalExpression "config.boot.kernelPackages.nvidiaPackages.stable";
      description = "Driver. Pascal (GTX 10xx) is only supported up to nvidiaPackages.legacy_580.";
    };
  };

  config = lib.mkIf cfg.enable {
    hardware.graphics = {
      enable = true;
      enable32Bit = true;
      extraPackages = [ pkgs.nvidia-vaapi-driver ];
    };

    services.xserver.videoDrivers = [ "nvidia" ];

    hardware.nvidia = {
      inherit (cfg) open package;
      modesetting.enable = true;
      powerManagement.enable = true; # preserve VRAM across suspend
      nvidiaSettings = true;
    };

    boot.kernelParams = [ "nvidia-drm.fbdev=1" ];

    environment.sessionVariables = {
      LIBVA_DRIVER_NAME = "nvidia";
      __GLX_VENDOR_LIBRARY_NAME = "nvidia";
      NVD_BACKEND = "direct";
      GBM_BACKEND = "nvidia-drm";
    };
  };
}
