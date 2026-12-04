# Hand-written from a scan of the live system (Omarchy USB, 2026-12-02); the
# installer had no nixos-generate-config. Laptop-specific bits come from
# nixos-hardware (dell-xps-15-9500) in default.nix.
{
  config,
  lib,
  modulesPath,
  ...
}:
{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  # NVMe for root (in AHCI mode, no VMD), USB/SD card reader for rescue media
  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "ahci"
    "nvme"
    "thunderbolt"
    "usb_storage"
    "sd_mod"
    "rtsx_pci_sdmmc"
  ];
  boot.kernelModules = [ "kvm-intel" ];

  # QCA6390 Wi-Fi (ath11k) needs its firmware blobs
  hardware.enableRedistributableFirmware = true;

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
