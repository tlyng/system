{ config, lib, pkgs, ... }:
let
  cfg = config.my.hardware.nvidia;

  # "PCI:0:2:0" (decimal, as hardware.nvidia.prime wants) -> "0000:00:02.0" (sysfs)
  sysfsAddr =
    busId:
    let
      parts = map lib.toInt (lib.tail (lib.splitString ":" busId));
      hex = n: width: lib.fixedWidthString width "0" (lib.toLower (lib.toHexString n));
    in
    "0000:${hex (lib.elemAt parts 0) 2}:${hex (lib.elemAt parts 1) 2}.${hex (lib.elemAt parts 2) 1}";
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

    # Offload: Hyprland (aquamarine) renders and scans out on the Intel iGPU only,
    # otherwise it opens the NVIDIA card too and keeps it awake. card0/card1
    # numbering isn't stable, so point at a udev symlink.
    services.udev.extraRules = lib.mkIf cfg.prime.offload ''
      SUBSYSTEM=="drm", KERNEL=="card*", KERNELS=="${sysfsAddr cfg.prime.intelBusId}", SYMLINK+="dri/igpu"
    '';
    # NVIDIA as the only GPU: make everything use it. With offload these would drag
    # every program (and the compositor) onto the dGPU, so leave them unset there.
    environment.sessionVariables =
      if cfg.prime.offload then
        { AQ_DRM_DEVICES = "/dev/dri/igpu"; }
      else
        {
          LIBVA_DRIVER_NAME = "nvidia";
          __GLX_VENDOR_LIBRARY_NAME = "nvidia";
          NVD_BACKEND = "direct";
          GBM_BACKEND = "nvidia-drm";
        };
  };
}
