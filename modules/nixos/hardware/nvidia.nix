{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.hardware.nvidia;
  hybrid = cfg.prime.offload;
  nvidiaPrimary = hybrid && cfg.prime.primary == "nvidia";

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
    earlyLoad = lib.mkEnableOption ''
      the driver in the initrd, for a graphical boot splash (Plymouth) on a
      desktop whose screen hangs off the NVIDIA card. Not for hybrid laptops: their
      panel is on the iGPU (i915)'';
    package = lib.mkOption {
      type = lib.types.package;
      default = config.boot.kernelPackages.nvidiaPackages.stable;
      defaultText = lib.literalExpression "config.boot.kernelPackages.nvidiaPackages.stable";
      description = "Driver. Pascal (GTX 10xx) is only supported up to nvidiaPackages.legacy_580.";
    };
    # Hybrid laptops (Intel iGPU wired to the panel + NVIDIA dGPU). Programs run on
    # the dGPU with `nvidia-offload <cmd>`; `primary` picks what Hyprland renders on.
    prime = {
      offload = lib.mkEnableOption "PRIME render offload (hybrid Intel + NVIDIA)";
      primary = lib.mkOption {
        type = lib.types.enum [
          "intel"
          "nvidia"
        ];
        default = "intel";
        description = ''
          GPU Hyprland renders the desktop on. intel: NVIDIA can power down while idle
          (best battery). nvidia: faster desktop; frames are copied to the iGPU for
          the panel, and the dGPU stays on. Only works if the dGPU has display
          outputs (KMS connectors); aquamarine skips render-only GPUs (XPS 15 9500).
        '';
      };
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
      # Offload with an Intel desktop: power the GPU down while nothing uses it
      powerManagement.finegrained = hybrid && !nvidiaPrimary;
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

    # Load the driver in the initrd, so Plymouth (and the LUKS prompt) get a
    # native-resolution framebuffer instead of a black screen/fallback.
    boot.initrd.kernelModules = lib.mkIf cfg.earlyLoad [
      "nvidia"
      "nvidia_modeset"
      "nvidia_uvm"
      "nvidia_drm"
    ];
    # ...which brings the GSP firmware: ~130 MB per initrd instead of ~50 MB. Keep
    # fewer boot entries so a 1 GB ESP doesn't fill up.
    boot.loader.systemd-boot.configurationLimit = lib.mkIf cfg.earlyLoad 5;

    # Hybrid: tell Hyprland (aquamarine) which GPUs to use; the first renders.
    # card0/card1 numbering isn't stable, so point at udev symlinks.
    #   intel primary:  iGPU only (otherwise it opens the dGPU too and keeps it awake)
    #   nvidia primary: dGPU renders, iGPU scans out to the built-in panel
    services.udev.extraRules = lib.mkIf hybrid ''
      SUBSYSTEM=="drm", KERNEL=="card*", KERNELS=="${sysfsAddr cfg.prime.intelBusId}", SYMLINK+="dri/igpu"
      SUBSYSTEM=="drm", KERNEL=="card*", KERNELS=="${sysfsAddr cfg.prime.nvidiaBusId}", SYMLINK+="dri/dgpu"
    '';
    environment.sessionVariables =
      if !hybrid then
        # NVIDIA as the only GPU: make everything use it
        {
          LIBVA_DRIVER_NAME = "nvidia";
          __GLX_VENDOR_LIBRARY_NAME = "nvidia";
          NVD_BACKEND = "direct";
          GBM_BACKEND = "nvidia-drm";
        }
      else if nvidiaPrimary then
        # GBM_BACKEND stays unset: allocations on the iGPU (scanout) must use Mesa
        {
          AQ_DRM_DEVICES = "/dev/dri/dgpu:/dev/dri/igpu";
          LIBVA_DRIVER_NAME = "nvidia";
          __GLX_VENDOR_LIBRARY_NAME = "nvidia";
          NVD_BACKEND = "direct";
        }
      else
        { AQ_DRM_DEVICES = "/dev/dri/igpu"; };
  };
}
