# Forgejo Actions runner in the cluster: forgejo-runner plus a Docker-in-Docker
# sidecar (the runner has no Kubernetes backend). Jobs run as containers in that
# Docker and get its socket at /var/run/docker.sock, so `docker build` works.
#
# dind is privileged: a workflow could reach the node. Fine while only trusted
# repos run jobs (registration is off on Forgejo).
#
# Offline registration with a shared secret, created by hand (never in the store)
# and registered once with Forgejo:
#   head -c 20 /dev/urandom | od -An -tx1 | tr -d ' \n' \
#     | kubectl -n forgejo-runner create secret generic runner-secret --from-file=secret=/dev/stdin
#   kubectl -n forgejo-runner get secret runner-secret -o jsonpath='{.data.secret}' | base64 -d \
#     | kubectl -n forgejo exec -i deploy/forgejo -c forgejo -- sh -c 'umask 077; f=$(mktemp); cat > $f;
#         forgejo forgejo-cli actions register --name k8s --secret-file $f; rc=$?; rm -f $f; exit $rc'
# (forgejo-cli's --secret-stdin wants an argument despite its help text; --secret-file works.)
# Then restart the runner pod if it gave up meanwhile.
# The runner's UUID is derived from the secret at pod start (as forgejo-runner's
# create-runner-file does), so the config in the store carries neither.
{ config, lib, ... }:
let
  cfg = config.my.k8s.forgejo.runner;
  forgejo = config.my.k8s.forgejo;
  gw = config.my.k8s.gateway;
  isServer = config.my.k8s.k3s.enable && config.my.k8s.k3s.role == "server";
  ns = "forgejo-runner";
  socket = "/run/dind/docker.sock";

  runnerConfig = {
    log.level = "info";
    runner = {
      inherit (cfg) capacity labels;
      timeout = "3h";
    };
    cache = {
      enabled = true;
      dir = "/data/cache";
    };
    container = {
      network = ""; # a fresh bridge network per job
      docker_host = "unix://${socket}"; # mounted into jobs as /var/run/docker.sock
      valid_volumes = [ ];
      # Check for a newer image (e.g. ci/go:latest) on every job; layers stay cached
      force_pull = true;
    };
    server.connections.forgejo = {
      # In-cluster, no trip through the router
      url = "http://forgejo-http.forgejo.svc:3000/";
      uuid = "@UUID@";
      token_url = "file:/secrets/runner/secret";
    };
  };
in
{
  options.my.k8s.forgejo.runner = {
    enable = lib.mkEnableOption "Forgejo Actions runner (Docker-in-Docker)";
    capacity = lib.mkOption {
      type = lib.types.ints.positive;
      default = 4;
      description = "Jobs run at the same time.";
    };
    labels = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "docker:docker://data.forgejo.org/oci/node:22-bookworm"
        "ubuntu-latest:docker://ghcr.io/catthehacker/ubuntu:act-24.04"
        "ubuntu-24.04:docker://ghcr.io/catthehacker/ubuntu:act-24.04"
        # Images from git.tlyng.no/ci/images (Nix-built, signed); release tooling
        # only in the *release images
        "base:docker://oci.tlyng.no/ci/base:latest"
        "go:docker://oci.tlyng.no/ci/go:latest"
        "release:docker://oci.tlyng.no/ci/release:latest"
        "go-release:docker://oci.tlyng.no/ci/go-release:latest"
        "rust:docker://oci.tlyng.no/ci/rust:latest"
        "rust-release:docker://oci.tlyng.no/ci/rust-release:latest"
      ];
      description = "`runs-on` names and the image each runs in.";
    };
    sandbox = lib.mkOption {
      type = lib.types.bool;
      default = config.my.k8s.kata.enable;
      defaultText = lib.literalExpression "config.my.k8s.kata.enable";
      description = ''
        Run the runner pod in a Kata VM (RuntimeClass kata-clh): the privileged
        Docker-in-Docker, and every job in it, is then confined to that VM.
        Docker's data lives on a Longhorn block volume formatted inside the VM
        (overlay2 doesn't work on Kata's shared filesystem).
      '';
    };
  };

  config = lib.mkIf (cfg.enable && forgejo.enable && isServer) {
    services.k3s.manifests.forgejo-runner.content = [
      {
        apiVersion = "v1";
        kind = "Namespace";
        metadata.name = ns;
      }
      {
        apiVersion = "v1";
        kind = "ConfigMap";
        metadata = {
          name = "runner-config";
          namespace = ns;
        };
        data."config.yml" = builtins.toJSON runnerConfig; # JSON is YAML
      }
      {
        # Docker images/layers and the actions cache survive restarts. local-path:
        # a cache needs no replicas, and the pod is pinned to that node anyway.
        apiVersion = "v1";
        kind = "PersistentVolumeClaim";
        metadata = {
          name = "runner-data";
          namespace = ns;
        };
        spec = {
          accessModes = [ "ReadWriteOnce" ];
          storageClassName = "local-path";
          resources.requests.storage = "100Gi";
        };
      }
    ]
    ++ lib.optional cfg.sandbox {
      # Docker's data inside the Kata VM: a raw disk, ext4 formatted in the VM.
      # Single replica (longhorn-single): it's a cache.
      apiVersion = "v1";
      kind = "PersistentVolumeClaim";
      metadata = {
        name = "runner-docker";
        namespace = ns;
      };
      spec = {
        accessModes = [ "ReadWriteOnce" ];
        volumeMode = "Block";
        storageClassName = "longhorn-single";
        resources.requests.storage = "100Gi";
      };
    }
    ++ [
      {
        apiVersion = "apps/v1";
        kind = "Deployment";
        metadata = {
          name = "forgejo-runner";
          namespace = ns;
        };
        spec = {
          replicas = 1;
          strategy.type = "Recreate"; # RWO volume
          selector.matchLabels.app = "forgejo-runner";
          template = {
            metadata = {
              labels.app = "forgejo-runner";
              # Restart when the config changes
              annotations."checksum/config" = builtins.hashString "sha256" (builtins.toJSON runnerConfig);
            };
            spec = {
              nodeSelector."kubernetes.io/hostname" = gw.node;
              automountServiceAccountToken = false;
              # dind stops cleanly (sync + unmount) before the VM goes away
              terminationGracePeriodSeconds = 120;
              initContainers = [
                {
                  # UUID = first 16 characters of the secret, taken as bytes
                  name = "config";
                  image = "docker.io/library/busybox:1.37";
                  command = [
                    "sh"
                    "-ec"
                    ''
                      h=$(head -c 16 /secrets/runner/secret | od -An -tx1 | tr -d ' \n')
                      uuid="$(echo $h | cut -c1-8)-$(echo $h | cut -c9-12)-$(echo $h | cut -c13-16)-$(echo $h | cut -c17-20)-$(echo $h | cut -c21-32)"
                      sed "s/@UUID@/$uuid/" /config/config.yml > /data/config.yml
                      mkdir -p /data/cache
                      chown -R 1000:1000 /data/config.yml /data/cache
                    ''
                  ];
                  volumeMounts = [
                    {
                      name = "config";
                      mountPath = "/config";
                    }
                    {
                      name = "secret";
                      mountPath = "/secrets/runner";
                    }
                    {
                      name = "data";
                      mountPath = "/data";
                      subPath = "runner";
                    }
                  ];
                }
              ]
              ++ lib.optional cfg.sandbox {
                # ext4 on the docker disk, once (busybox blkid can't tell a blank disk)
                name = "format";
                image = "docker.io/library/alpine:3";
                securityContext.privileged = true;
                command = [
                  "sh"
                  "-ec"
                  ''
                    apk add -q --no-cache e2fsprogs
                    if dumpe2fs -h /dev/docker-disk >/dev/null 2>&1; then
                      echo "docker disk: ext4 present"
                    else
                      mkfs.ext4 -q -L docker /dev/docker-disk && sync && echo "docker disk: formatted"
                    fi
                  ''
                ];
                volumeDevices = [
                  {
                    name = "docker-disk";
                    devicePath = "/dev/docker-disk";
                  }
                ];
              };
              runtimeClassName = if cfg.sandbox then "kata-clh" else null;
              containers = [
                {
                  name = "runner";
                  image = "code.forgejo.org/forgejo/runner:13.3.0";
                  command = [
                    "/bin/sh"
                    "-c"
                    ''
                      until [ -S ${socket} ]; do echo 'waiting for docker'; sleep 2; done
                      exec forgejo-runner daemon --config /data/config.yml
                    ''
                  ];
                  env = [
                    {
                      name = "DOCKER_HOST";
                      value = "unix://${socket}";
                    }
                  ];
                  securityContext = {
                    runAsUser = 1000;
                    runAsGroup = 1000;
                    allowPrivilegeEscalation = false;
                    capabilities.drop = [ "ALL" ];
                  };
                  volumeMounts = [
                    {
                      name = "dind-socket";
                      mountPath = "/run/dind";
                    }
                    {
                      name = "secret";
                      mountPath = "/secrets/runner";
                      readOnly = true;
                    }
                    {
                      name = "data";
                      mountPath = "/data";
                      subPath = "runner";
                    }
                  ];
                }
                (
                  {
                    # Unix socket only (no TCP listener other pods could reach);
                    # group 1000 so the runner (uid/gid 1000) can use it
                    name = "dind";
                    image = "docker.io/library/docker:29.10.1-dind";
                    securityContext.privileged = true; # inside its VM when sandboxed
                  }
                  // (
                    if cfg.sandbox then
                      {
                        command = [
                          "sh"
                          "-ec"
                          ''
                            mkdir -p /var/lib/docker
                            mount -t ext4 /dev/docker-disk /var/lib/docker
                            dind dockerd --host=unix://${socket} --group=1000 &
                            pid=$!
                            # Stop dockerd and flush to the disk before the VM is torn down
                            trap 'kill -TERM $pid; wait $pid; sync; umount /var/lib/docker' TERM INT
                            wait $pid
                          ''
                        ];
                        # Kata sizes the VM from the limits (base VM: 1 vCPU, 2 GiB)
                        resources = {
                          requests = {
                            cpu = "2";
                            memory = "4Gi";
                          };
                          limits = {
                            cpu = "12";
                            memory = "24Gi";
                          };
                        };
                        volumeDevices = [
                          {
                            name = "docker-disk";
                            devicePath = "/dev/docker-disk";
                          }
                        ];
                        volumeMounts = [
                          {
                            name = "dind-socket";
                            mountPath = "/run/dind";
                          }
                        ];
                      }
                    else
                      {
                        command = [
                          "dind"
                          "dockerd"
                          "--host=unix://${socket}"
                          "--group=1000"
                        ];
                        volumeMounts = [
                          {
                            name = "dind-socket";
                            mountPath = "/run/dind";
                          }
                          {
                            name = "data";
                            mountPath = "/var/lib/docker";
                            subPath = "docker";
                          }
                        ];
                      }
                  )
                )
              ];
              volumes = [
                {
                  name = "config";
                  configMap.name = "runner-config";
                }
                {
                  # Pod waits here until the secret exists
                  name = "secret";
                  secret.secretName = "runner-secret";
                }
                {
                  # In a Kata VM only a memory-backed emptyDir is local to the guest;
                  # the default one is shared via virtio-fs, where unix sockets don't
                  # work between containers
                  name = "dind-socket";
                  emptyDir = lib.optionalAttrs cfg.sandbox { medium = "Memory"; };
                }
                {
                  name = "data";
                  persistentVolumeClaim.claimName = "runner-data";
                }
              ]
              ++ lib.optional cfg.sandbox {
                name = "docker-disk";
                persistentVolumeClaim.claimName = "runner-docker";
              };
            };
          };
        };
      }
    ];
  };
}
