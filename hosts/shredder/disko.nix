# Disk layout for shredder: GPT -> ESP + LUKS -> btrfs subvolumes.
#
# OS: nvme1n1 (Kingston FURY 2TB, ...7416). Longhorn: nvme2n1 (Kingston FURY
# 2TB, ...78B1). Pinned by id so a reordered /dev/nvmeX can never wipe the wrong
# drive. nvme0n1 (Windows) and nvme3n1 (old Ubuntu) are left alone.
#
# disko-install reads the LUKS passphrase from /tmp/secret.key at format time:
#   echo -n 'your passphrase' > /tmp/secret.key
{
  # Mount /home and /var/log in the initrd: users are created during activation,
  # which runs before systemd mounts /home, so a new user's home directory would
  # land on the root subvolume underneath the mount point; same for early logs
  # in /var/log (see hosts/xps/disko.nix)
  fileSystems."/home".neededForBoot = true;
  fileSystems."/var/log".neededForBoot = true;

  disko.devices.disk.main = {
    type = "disk";
    device = "/dev/disk/by-id/nvme-KINGSTON_SFYRD2000G_50026B7686927416";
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
              extraArgs = [ "-f" ];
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
                "/swap" = {
                  mountpoint = "/.swapvol";
                  swap.swapfile.size = "16G";
                };
              };
            };
          };
        };
      };
    };
  };

  # Longhorn storage (k3s): the second, empty Kingston FURY 2TB (nvme2n1)
  disko.devices.disk.longhorn = {
    type = "disk";
    device = "/dev/disk/by-id/nvme-KINGSTON_SFYRD2000G_50026B76869178B1";
    content = {
      type = "gpt";
      partitions.longhorn = {
        size = "100%";
        content = {
          type = "filesystem";
          format = "ext4";
          extraArgs = [
            "-L"
            "longhorn"
          ];
          mountpoint = "/var/lib/longhorn";
          mountOptions = [
            "noatime"
            "nofail"
          ];
        };
      };
    };
  };
}
