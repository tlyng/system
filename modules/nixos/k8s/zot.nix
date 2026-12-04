# zot OCI registry in the cluster, served through the public Gateway at `host`.
#
# Pushes and everything else need a login (htpasswd, bcrypt); anonymous users may
# only pull the anonymousPull repos. The htpasswd file is a secret created by hand,
# never in the store; zot waits for it:
#   nix shell nixpkgs#apacheHttpd -c htpasswd -nB <user> \
#     | kubectl -n zot create secret generic zot-htpasswd --from-file=htpasswd=/dev/stdin
# Web UI and search at https://<host>/.
{ config, lib, ... }:
let
  cfg = config.my.k8s.zot;
  gw = config.my.k8s.gateway;
  isServer = config.my.k8s.k3s.enable && config.my.k8s.k3s.role == "server";
in
{
  options.my.k8s.zot = {
    enable = lib.mkEnableOption "zot registry";
    host = lib.mkOption {
      type = lib.types.str;
      example = "oci.tlyng.no";
    };
    storageSize = lib.mkOption {
      type = lib.types.str;
      default = "100Gi";
    };
    anonymousPull = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "ci/**" ];
      description = "Repository globs anyone may pull without logging in.";
    };
    admins = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "torkel" ];
      description = "htpasswd users in adminPolicy; only they may upload cosign public keys.";
    };
  };

  config = lib.mkIf (cfg.enable && isServer) {
    assertions = [
      {
        assertion = gw.enable;
        message = "my.k8s.zot needs my.k8s.gateway";
      }
    ];

    my.k8s.gateway.hosts = [ cfg.host ];

    services.k3s.autoDeployCharts.zot = {
      name = "zot";
      repo = "https://zotregistry.dev/helm-charts";
      version = "0.1.136";
      hash = "sha256-soFkJobBCM1WFlZU22u2gGaVZKMa4xXH317JZhsNblk=";
      targetNamespace = "zot";
      createNamespace = true;
      values = {
        nodeSelector."kubernetes.io/hostname" = gw.node;

        # StatefulSet with a Longhorn volume
        persistence = true;
        pvc = {
          storageClassName = "longhorn";
          storage = cfg.storageSize;
        };

        externalSecrets = [
          {
            secretName = "zot-htpasswd";
            mountPath = "/secrets/htpasswd";
          }
        ];

        # Rendered into a Secret and mounted as /etc/zot/config.json. The chart's
        # default config.json (configFiles) must be removed (null) for this to apply.
        configFiles."config.json" = null;
        config = {
          storage = {
            rootDirectory = "/var/lib/registry";
            dedupe = true;
            gc = true;
          };
          http = {
            address = "0.0.0.0";
            port = "5000";
            externalUrl = "https://${cfg.host}";
            realm = "zot";
            auth.htpasswd.path = "/secrets/htpasswd/htpasswd";
            # Logged-in users may do anything. Anonymous users may only pull the
            # anonymousPull repos (CI build images the runner's Docker pulls without
            # credentials; no secrets in them).
            accessControl = {
              repositories = {
                "**".defaultPolicy = [
                  "read"
                  "create"
                  "update"
                  "delete"
                ];
              }
              // lib.genAttrs cfg.anonymousPull (_: {
                defaultPolicy = [
                  "read"
                  "create"
                  "update"
                  "delete"
                ];
                anonymousPolicy = [ "read" ];
              });
              adminPolicy = {
                users = cfg.admins;
                actions = [
                  "read"
                  "create"
                  "update"
                  "delete"
                ];
              };
            };
          };
          log.level = "info";
          extensions = {
            search = {
              enable = true;
              # zot scans images itself (Trivy) and shows CVEs in the UI; scans run
              # every 15 min, this only sets how often the Trivy DB is refreshed
              cve.updateInterval = "6h";
            };
            # Verify cosign signatures (legacy and v3 bundles) against uploaded keys:
            #   curl -u <admin> --data-binary @cosign.pub https://<host>/v2/_zot/ext/cosign
            trust = {
              enable = true;
              cosign = true;
            };
            ui.enable = true;
          };
        };

        httproute = {
          enabled = true;
          # Only the HTTPS listener; port 80 keeps redirecting
          parentRefs = [
            {
              name = "public";
              namespace = "envoy-gateway-system";
              sectionName = "https-" + builtins.replaceStrings [ "." ] [ "-" ] cfg.host;
            }
          ];
          hostnames = [ cfg.host ];
          rules = [
            {
              matches = [
                {
                  path = {
                    type = "PathPrefix";
                    value = "/";
                  };
                }
              ];
              # No route timeout: Envoy's default 15s would cut large layer pushes/pulls
              timeouts.request = "0s";
            }
          ];
        };
      };
    };
  };
}
