# Disk layout for ripper (headless, unencrypted so it boots unattended).
#
#   Samsung 960 EVO 1TB  -> OS: ESP + btrfs (root, home, nix, log, swap)
#   Kingston A2000 1TB   -> /srv: general data (btrfs)
#   Kingston FURY 1.8TB  -> /var/lib/longhorn: Longhorn (k3s storage), ext4
{
  # Mount /home and /var/log in the initrd: users are created during activation,
  # which runs before systemd mounts /home, so a new user's home directory would
  # land on the root subvolume underneath the mount point; same for early logs
  # in /var/log (see hosts/xps/disko.nix)
  fileSystems."/home".neededForBoot = true;
  fileSystems."/var/log".neededForBoot = true;

  disko.devices.disk = {
    main = {
      type = "disk";
      device = "/dev/disk/by-id/nvme-Samsung_SSD_960_EVO_1TB_S3ETNX0J506268Y";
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
          root = {
            size = "100%";
            content = {
              type = "btrfs";
              extraArgs = [
                "-f"
                "-L"
                "ripper"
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
                "/swap" = {
                  mountpoint = "/.swapvol";
                  swap.swapfile.size = "8G";
                };
              };
            };
          };
        };
      };
    };

    data = {
      type = "disk";
      device = "/dev/disk/by-id/nvme-KINGSTON_SA2000M81000G_50026B768465CBBC";
      content = {
        type = "gpt";
        partitions.data = {
          size = "100%";
          content = {
            type = "btrfs";
            extraArgs = [
              "-f"
              "-L"
              "data"
            ];
            subvolumes."/srv" = {
              mountpoint = "/srv";
              mountOptions = [
                "compress=zstd"
                "noatime"
              ];
            };
          };
        };
      };
    };

    longhorn = {
      type = "disk";
      device = "/dev/disk/by-id/nvme-KINGSTON_SFYRD2000G_50026B7686927424";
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
  };
}
