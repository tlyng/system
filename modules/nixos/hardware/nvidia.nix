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
    # Hybrid laptops: the Intel iGPU drives the display, the NVIDIA GPU sleeps until a
    # program is started with `nvidia-offload <cmd>`
    prime = {
      offload = lib.mkEnableOption "PRIME render offload (Intel iGPU primary)";
      intelBusId = lib.mkOption {
        type = lib.types.str;
        example = "PCI:0:2:0";
        description = "From lspci `00:02.0` -> PCI:0:2:0 (decimal).";
      };
      nvidiaBusId = lib.mkOption {
        type = lib.types.str;
        example = "PCI:1:0:0";
      };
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
      # Offload: power the GPU down completely while nothing uses it
      powerManagement.finegrained = cfg.prime.offload;
      nvidiaSettings = true;
      prime = lib.mkIf cfg.prime.offload {
        offload = {
          enable = true;
          enableOffloadCmd = true; # nvidia-offload <cmd>
        };
        inherit (cfg.prime) intelBusId nvidiaBusId;
      };
    };

    boot.kernelParams = [ "nvidia-drm.fbdev=1" ];

    # NVIDIA as the only GPU: make everything use it. With offload these would drag
    # every program (and the compositor) onto the dGPU, so leave them unset there.
    environment.sessionVariables = lib.mkIf (!cfg.prime.offload) {
      LIBVA_DRIVER_NAME = "nvidia";
      __GLX_VENDOR_LIBRARY_NAME = "nvidia";
      NVD_BACKEND = "direct";
      GBM_BACKEND = "nvidia-drm";
    };
  };
}
