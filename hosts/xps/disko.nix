# Disk layout for xps: the whole 1 TB NVMe, GPT -> ESP + LUKS -> btrfs subvolumes.
# Pinned by id (SK hynix PC611, serial NJ11N602213001I3J).
#
# disko-install reads the LUKS passphrase from /tmp/secret.key at format time.
{
  # Mount /home in the initrd: users are created during activation, which runs
  # before systemd mounts /home, so a new user's home directory otherwise lands
  # on the root subvolume underneath the mount point (andrea, 2026-12-02)
  fileSystems."/home".neededForBoot = true;
  # Same for /var/log: activation and early services log before it's mounted
  fileSystems."/var/log".neededForBoot = true;

  disko.devices.disk.main = {
    type = "disk";
    device = "/dev/disk/by-id/nvme-PC611_NVMe_SK_hynix_1TB_NJ11N602213001I3J";
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };
        luks = {
          size = "100%";
          content = {
            type = "luks";
            name = "cryptroot";
            passwordFile = "/tmp/secret.key";
            settings.allowDiscards = true;
            content = {
              type = "btrfs";
              extraArgs = [
                "-f"
                "-L"
                "xps"
              ];
              subvolumes = {
                "/root" = {
                  mountpoint = "/";
                  mountOptions = [
                    "compress=zstd"
                    "noatime"
                  ];
                };
                "/home" = {
                  mountpoint = "/home";
                  mountOptions = [
                    "compress=zstd"
                    "noatime"
                  ];
                };
                "/nix" = {
                  mountpoint = "/nix";
                  mountOptions = [
                    "compress=zstd"
                    "noatime"
                  ];
                };
                "/log" = {
                  mountpoint = "/var/log";
                  mountOptions = [
                    "compress=zstd"
                    "noatime"
                  ];
                };
                # 32 GB RAM: room to hibernate later (would also need resume_offset)
                "/swap" = {
                  mountpoint = "/.swapvol";
                  swap.swapfile.size = "34G";
                };
              };
            };
          };
        };
      };
    };
  };
}
