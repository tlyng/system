# Remote builds and a LAN binary cache on one host (ripper).
#
# Server: Nix builds for the other hosts over SSH (nix.sshServe: the `nix-ssh` user
# can only talk to the Nix daemon, no shell), and serves its store as a signed
# binary cache with harmonia. Whatever ripper builds or downloads, the others then
# fetch from it over the LAN instead of building it or downloading it again.
#
# Clients: send builds to the server (Nix falls back to building locally when it
# can't be reached, e.g. a laptop away from home) and use its cache.
#
# Keys are made on the hosts, never committed:
#   server: /var/lib/harmonia/cache-key (signing key; public half -> cacheKey)
#   client: /etc/nix/builder_ed25519, created on first boot (public half -> server's clientKeys)
{
  config,
  lib,
  pkgs,
  ...
}:
let
  server = config.my.buildServer;
  client = config.my.buildClient;
  builderKey = "/etc/nix/builder_ed25519";
in
{
  options.my.buildServer = {
    enable = lib.mkEnableOption "remote builds and a binary cache for the other hosts";
    cachePort = lib.mkOption {
      type = lib.types.port;
      default = 5000;
    };
    clientKeys = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "SSH public keys (each client's ${builderKey}.pub) allowed to build here.";
    };
  };

  options.my.buildClient = {
    enable = lib.mkEnableOption "building on and fetching from the build server";
    address = lib.mkOption {
      type = lib.types.str;
      default = "10.0.1.14"; # ripper
    };
    sshPort = lib.mkOption {
      type = lib.types.port;
      default = 2222;
    };
    cachePort = lib.mkOption {
      type = lib.types.port;
      default = 5000;
    };
    hostKey = lib.mkOption {
      type = lib.types.str;
      description = "The server's SSH host key (/etc/ssh/ssh_host_ed25519_key.pub).";
    };
    cacheKey = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "The server's cache signing key (public). null: remote builds only, no cache.";
    };
    maxJobs = lib.mkOption {
      type = lib.types.int;
      default = 8;
      description = "Builds sent to the server at once.";
    };
  };

  config = lib.mkMerge [
    (lib.mkIf server.enable {
      nix.sshServe = {
        enable = true;
        protocol = "ssh-ng";
        write = true; # clients upload build inputs
        trusted = true; # and the server signs and keeps what it builds for them
        keys = server.clientKeys;
      };

      services.harmonia.cache = {
        enable = true;
        signKeyPaths = [ "/var/lib/harmonia/cache-key" ];
        settings.bind = "[::]:${toString server.cachePort}";
      };
      networking.firewall.allowedTCPPorts = [ server.cachePort ];

      # Create the signing key once
      systemd.services.harmonia-cache-key = {
        description = "Create the binary cache signing key";
        wantedBy = [ "multi-user.target" ];
        before = [ "harmonia.service" ];
        requiredBy = [ "harmonia.service" ];
        unitConfig.ConditionPathExists = "!/var/lib/harmonia/cache-key";
        serviceConfig.Type = "oneshot";
        script = ''
          install -d -m 700 /var/lib/harmonia
          umask 077
          ${config.nix.package}/bin/nix key generate-secret --key-name ${config.networking.hostName}-1 \
            > /var/lib/harmonia/cache-key
          ${config.nix.package}/bin/nix key convert-secret-to-public \
            < /var/lib/harmonia/cache-key > /var/lib/harmonia/cache-key.pub
        '';
      };
    })

    (lib.mkIf client.enable {
      nix.distributedBuilds = true;
      nix.buildMachines = [
        {
          hostName = "nix-builder";
          protocol = "ssh-ng";
          sshUser = "nix-ssh";
          sshKey = builderKey;
          systems = [
            "x86_64-linux"
            "i686-linux"
          ];
          inherit (client) maxJobs;
          speedFactor = 4;
          supportedFeatures = [
            "nixos-test"
            "benchmark"
            "big-parallel"
            "kvm"
          ];
        }
      ];

      nix.settings = {
        # The server downloads from the public caches itself instead of the client
        # uploading everything to it
        builders-use-substitutes = true;
        # Away from home: give up on the server quickly, then build locally
        connect-timeout = 5;
        fallback = true;
      }
      // lib.optionalAttrs (client.cacheKey != null) {
        # Tried before cache.nixos.org (priority 40)
        extra-substituters = [ "http://${client.address}:${toString client.cachePort}?priority=30" ];
        extra-trusted-public-keys = [ client.cacheKey ];
      };

      # nix-daemon (root) reaches the server through this alias
      programs.ssh.extraConfig = ''
        Host nix-builder
          HostName ${client.address}
          Port ${toString client.sshPort}
          ConnectTimeout 3
      '';
      programs.ssh.knownHosts.nix-builder = {
        hostNames = [ "[${client.address}]:${toString client.sshPort}" ];
        publicKey = client.hostKey;
      };

      # The client's build key, created once
      systemd.services.nix-builder-key = {
        description = "Create the SSH key for remote Nix builds";
        wantedBy = [ "multi-user.target" ];
        unitConfig.ConditionPathExists = "!${builderKey}";
        serviceConfig.Type = "oneshot";
        script = ''
          ${pkgs.openssh}/bin/ssh-keygen -t ed25519 -N "" -C "nix-builder@${config.networking.hostName}" -f ${builderKey}
        '';
      };
    })
  ];
}
