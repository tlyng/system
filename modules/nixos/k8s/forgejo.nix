# Forgejo (git forge) in the cluster, served through the public Gateway:
# HTTPS on `host` (certificate via my.k8s.gateway.hosts) and git SSH on port 22
# (Gateway TCP listener "ssh"; host sshd lives on 2222).
#
# SQLite on a Longhorn volume, pinned to the gateway node. The admin account's
# initial password is random, kept in the forgejo-admin secret, and must be
# changed at first login:
#   kubectl -n forgejo get secret forgejo-admin -o jsonpath='{.data.password}' | base64 -d
{ config, lib, ... }:
let
  cfg = config.my.k8s.forgejo;
  gw = config.my.k8s.gateway;
  isServer = config.my.k8s.k3s.enable && config.my.k8s.k3s.role == "server";
  gatewayRef = {
    name = "public";
    namespace = "envoy-gateway-system";
  };
in
{
  options.my.k8s.forgejo = {
    enable = lib.mkEnableOption "Forgejo";
    host = lib.mkOption {
      type = lib.types.str;
      example = "git.tlyng.no";
    };
    admin = {
      username = lib.mkOption { type = lib.types.str; };
      email = lib.mkOption { type = lib.types.str; };
    };
    storageSize = lib.mkOption {
      type = lib.types.str;
      default = "20Gi";
    };
  };

  config = lib.mkIf (cfg.enable && isServer) {
    assertions = [
      {
        assertion = gw.enable;
        message = "my.k8s.forgejo needs my.k8s.gateway";
      }
    ];

    my.k8s.gateway = {
      hosts = [ cfg.host ];
      tcpListeners.ssh = 22;
    };

    services.k3s.autoDeployCharts.forgejo = {
      name = "forgejo";
      repo = "oci://code.forgejo.org/forgejo-helm/forgejo";
      version = "17.3.3";
      hash = "sha256-MtFaRaeF1lJKRU1n8AVLgtK4p+jYoe6Jj441GdqR5Xs=";
      targetNamespace = "forgejo";
      createNamespace = true;
      values = {
        nodeSelector."kubernetes.io/hostname" = gw.node;

        persistence = {
          storageClass = "longhorn";
          size = cfg.storageSize;
        };

        httpRoute = {
          enabled = true;
          # Only the HTTPS listener; port 80 keeps redirecting
          parentRefs = [
            (gatewayRef // { sectionName = "https-" + builtins.replaceStrings [ "." ] [ "-" ] cfg.host; })
          ];
          hostnames = [ cfg.host ];
          # No route timeout: Envoy's default 15s would cut long clones/pushes over HTTPS
          matches.timeouts.request = "0s";
        };
        tcpRoute = {
          enabled = true;
          parentRefs = [ (gatewayRef // { sectionName = "ssh"; }) ];
        };

        gitea = {
          admin = {
            inherit (cfg.admin) username email;
            passwordMode = "initialOnlyRequireReset";
          };
          config = {
            server = {
              DOMAIN = cfg.host;
              ROOT_URL = "https://${cfg.host}/";
              SSH_DOMAIN = cfg.host;
              SSH_PORT = 22; # what clone URLs show (the Gateway's port)
              SSH_LISTEN_PORT = 2222; # rootless container
            };
            service.DISABLE_REGISTRATION = true;
            actions.ENABLED = true; # runners: forgejo-runner.nix
            session.COOKIE_SECURE = true;
            security.REVERSE_PROXY_TRUSTED_PROXIES = "10.42.0.0/16"; # Envoy pods
          };
        };
      };
    };
  };
}
