# omp in a throwaway Kata VM: `sandbox-omp "<task>"` copies the current git worktree
# into a fresh kata-clh pod (own kernel), runs omp there, and brings back its answer
# and a patch. Nothing is applied to the checkout automatically.
#
# Credentials never enter the VM. On `node`, a user service runs omp's auth broker
# (on the local ~/.omp credential store) and an auth gateway in front of it; the VM's
# omp sends every model request to the gateway with a client token that is limited to
# `models` and can be revoked by deleting it.
#
# The pods may only reach the gateway (and, with `nixEgress`, cache.nixos.org and the
# hosts this flake's inputs come from). The `driver` service account can only manage
# pods and the one token secret in the agent-sandbox namespace; sandbox-omp uses it,
# never the admin kubeconfig.
#
# One-time setup on `node`, after switching both hosts: `sandbox-omp setup`
# (creates the client token, restarts the gateway, writes ~/.kube/agent-sandbox.yaml).
{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.my.k8s.agentSandbox;
  isServer = config.my.k8s.k3s.enable && config.my.k8s.k3s.role == "server";
  isNode = config.my.k8s.k3s.enable && config.networking.hostName == cfg.node;
  ns = "agent-sandbox";
  user = config.my.user.name;
  omp = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.omp;
  brokerPort = 8765;
  gatewayUrl = "http://${cfg.gatewayAddress}:${toString cfg.gatewayPort}";

  # omp inside the VM: every model provider the gateway serves goes through it
  modelsYml = (pkgs.formats.yaml { }).generate "models.yml" {
    providers = lib.genAttrs (lib.unique (map (m: lib.head (lib.splitString "/" m)) cfg.models)) (_: {
      transport = "pi-native";
      baseUrl = gatewayUrl;
      apiKey = "OMP_GATEWAY_TOKEN"; # names the env var the pod gets from the secret
    });
  };

  # Providers with public model lists that omp probes even without a login (seen
  # through a logging proxy); in the VM they're dropped by the network policy, so
  # don't ask. Its shared catalog refresh (catalog.stencil.so) has no switch and stays
  # blocked: omp falls back to its bundled catalog.
  ompConfig = (pkgs.formats.yaml { }).generate "config.yml" {
    disabledProviders = [
      "alibaba-coding-plan"
      "alibaba-token-plan"
      "charm-hyper"
      "commandcode"
      "kilo"
      "venice"
      "zenmux"
      # local servers that don't exist in the VM
      "ollama"
      "lm-studio"
      "llama.cpp"
    ];
  };

  # Where Nix fetches this flake's inputs from, read from flake.lock so the
  # allow-list follows `nix flake update`
  flakeInputHosts =
    let
      lock = builtins.fromJSON (builtins.readFile ../../../../flake.lock);
      hostsOf =
        l:
        if l.type == "github" then
          [
            (l.host or "github.com")
            "api.github.com"
            "codeload.github.com"
          ]
        else if l.type == "gitlab" then
          [ (l.host or "gitlab.com") ]
        else
          let
            m = builtins.match "[a-z+]+://([^/:]+).*" (l.url or "");
          in
          if m == null then [ ] else m;
    in
    lib.unique (
      lib.concatMap (n: lib.optionals (n ? locked) (hostsOf n.locked)) (lib.attrValues lock.nodes)
    );

  nixConf = pkgs.writeText "nix.conf" ''
    experimental-features = nix-command flakes
    # Single-user Nix as root inside the VM; the VM is the boundary
    build-users-group =
    sandbox = false
  '';

  # Tag = output hash: every change is a new tag, so a pod never runs a stale image
  image = pkgs.dockerTools.buildLayeredImage {
    name = "localhost/omp-sandbox";
    contents = with pkgs; [
      omp
      bashInteractive
      coreutils
      findutils
      diffutils
      gnugrep
      gnused
      gawk
      gnutar
      gzip
      less
      git
      ripgrep
      fd
      jq
      nix
      dockerTools.usrBinEnv
      dockerTools.binSh
      dockerTools.caCertificates
      dockerTools.fakeNss
    ];
    includeNixDB = true; # Nix in the VM knows the image's store paths
    extraCommands = ''
      mkdir -p tmp work root/.omp/agent etc/nix
      chmod 1777 tmp
      cp ${modelsYml} root/.omp/agent/models.yml
      cp ${ompConfig} root/.omp/agent/config.yml
      cp ${nixConf} etc/nix/nix.conf
    '';
    config = {
      Cmd = [
        "sleep"
        "infinity"
      ];
      WorkingDir = "/work";
      Env = [
        "HOME=/root"
        "USER=root"
        "PATH=/bin"
        "SSL_CERT_FILE=/etc/ssl/certs/ca-bundle.crt"
        "NIX_SSL_CERT_FILE=/etc/ssl/certs/ca-bundle.crt"
      ];
    };
  };

  sandboxOmp = pkgs.writeShellApplication {
    name = "sandbox-omp";
    runtimeInputs = with pkgs; [
      kubectl
      git
      gnutar
      gzip
      jq
      coreutils
      systemd
    ];
    text = ''
      NAMESPACE=${ns}
      NODE=${cfg.node}
      IMAGE=${image.imageName}:${image.imageTag}
    ''
    + builtins.readFile ./sandbox-omp.sh;
  };

  # Rebuilt at every gateway start from the token file, so the token never enters
  # the store while the model grants stay declared here
  writeClients = pkgs.writeShellApplication {
    name = "omp-sandbox-clients";
    runtimeInputs = with pkgs; [
      coreutils
      jq
    ];
    text = ''
      dir=$HOME/.omp/agent-sandbox
      umask 077
      sha=$(tr -d '\n' < "$dir/client.token" | sha256sum | cut -d' ' -f1)
      jq -n --arg sha "$sha" --argjson models ${lib.escapeShellArg (builtins.toJSON cfg.models)} \
        '{ sandbox: { tokenSha256: $sha, models: $models } }' > "$dir/clients.json.tmp"
      mv "$dir/clients.json.tmp" "$dir/clients.json"
    '';
  };
in
{
  options.my.k8s.agentSandbox = {
    enable = lib.mkEnableOption "omp in throwaway Kata VMs (sandbox-omp)";
    node = lib.mkOption {
      type = lib.types.str;
      default = "shredder";
      description = "Node that runs the sandbox pods, the credential gateway and sandbox-omp.";
    };
    gatewayAddress = lib.mkOption {
      type = lib.types.str;
      default = "";
      example = "10.0.1.7";
      description = ''
        `node`'s own address; the gateway listens here. Pods reach it as the
        Cilium `host` entity; the LAN can't (the port is not opened in the firewall).
      '';
    };
    gatewayPort = lib.mkOption {
      type = lib.types.port;
      default = 4000;
    };
    models = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "anthropic/*" ];
      description = "Models the sandbox token may use (`provider/id` or `provider/*`).";
    };
    nixEgress = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Let the pods reach the hosts this flake's inputs come from (read from
        flake.lock) and cache.nixos.org over HTTPS, so Nix in the VM can fetch them
        (`nix eval`, `nix flake check`). Off: the gateway is the
        only destination.
      '';
    };
  };

  config = lib.mkMerge [
    (lib.mkIf (cfg.enable && isServer) {
      assertions = [
        {
          assertion = config.my.k8s.kata.enable && config.my.k8s.cilium.enable;
          message = "my.k8s.agentSandbox needs my.k8s.kata (RuntimeClass kata-clh) and my.k8s.cilium (network policy)";
        }
      ];

      services.k3s.manifests.agent-sandbox.content = [
        {
          apiVersion = "v1";
          kind = "Namespace";
          metadata = {
            name = ns;
            # No privileged pods, hostPath (a Kata VM would get the host path over
            # virtio-fs), host network/PID/IPC or extra capabilities
            labels."pod-security.kubernetes.io/enforce" = "baseline";
          };
        }
        {
          # The driver may create pods here; make sure every one is a Kata VM without
          # an API token, whatever spec it sends
          apiVersion = "admissionregistration.k8s.io/v1";
          kind = "ValidatingAdmissionPolicy";
          metadata.name = "agent-sandbox-pods";
          spec = {
            failurePolicy = "Fail";
            matchConstraints.resourceRules = [
              {
                apiGroups = [ "" ];
                apiVersions = [ "v1" ];
                operations = [
                  "CREATE"
                  "UPDATE"
                ];
                resources = [ "pods" ];
              }
            ];
            validations = [
              {
                expression = "has(object.spec.runtimeClassName) && object.spec.runtimeClassName == 'kata-clh'";
                message = "pods in ${ns} must run in a Kata VM (runtimeClassName: kata-clh)";
              }
              {
                expression = "has(object.spec.automountServiceAccountToken) && object.spec.automountServiceAccountToken == false";
                message = "pods in ${ns} must set automountServiceAccountToken: false";
              }
            ];
          };
        }
        {
          apiVersion = "admissionregistration.k8s.io/v1";
          kind = "ValidatingAdmissionPolicyBinding";
          metadata.name = "agent-sandbox-pods";
          spec = {
            policyName = "agent-sandbox-pods";
            validationActions = [ "Deny" ];
            matchResources.namespaceSelector.matchLabels."kubernetes.io/metadata.name" = ns;
          };
        }
        {
          apiVersion = "v1";
          kind = "ServiceAccount";
          metadata = {
            name = "driver";
            namespace = ns;
          };
          automountServiceAccountToken = false;
        }
        {
          apiVersion = "rbac.authorization.k8s.io/v1";
          kind = "Role";
          metadata = {
            name = "driver";
            namespace = ns;
          };
          rules = [
            {
              apiGroups = [ "" ];
              resources = [ "pods" ];
              verbs = [
                "create"
                "delete"
                "get"
                "list"
                "watch"
              ];
            }
            {
              apiGroups = [ "" ];
              resources = [ "pods/exec" ];
              verbs = [
                "create"
                "get"
              ];
            }
            {
              apiGroups = [ "" ];
              resources = [ "pods/log" ];
              verbs = [ "get" ];
            }
            {
              # the gateway client token, copied in by sandbox-omp
              apiGroups = [ "" ];
              resources = [ "secrets" ];
              verbs = [
                "create"
                "get"
                "patch"
              ];
            }
          ];
        }
        {
          apiVersion = "rbac.authorization.k8s.io/v1";
          kind = "RoleBinding";
          metadata = {
            name = "driver";
            namespace = ns;
          };
          roleRef = {
            apiGroup = "rbac.authorization.k8s.io";
            kind = "Role";
            name = "driver";
          };
          subjects = [
            {
              kind = "ServiceAccount";
              name = "driver";
              namespace = ns;
            }
          ];
        }
        {
          # Nothing gets in; out only to the gateway, DNS, and (nixEgress) Nix's hosts.
          # kubectl exec goes through the kubelet, not the pod network.
          apiVersion = "cilium.io/v2";
          kind = "CiliumNetworkPolicy";
          metadata = {
            name = "sandbox";
            namespace = ns;
          };
          spec = {
            endpointSelector = { };
            enableDefaultDeny = {
              ingress = true;
              egress = true;
            };
            egress = [
              {
                toEntities = [ "host" ];
                toPorts = [
                  {
                    ports = [
                      {
                        port = toString cfg.gatewayPort;
                        protocol = "TCP";
                      }
                    ];
                  }
                ];
              }
            ]
            ++ lib.optionals cfg.nixEgress [
              {
                # DNS through Cilium's proxy, so toFQDNs learns the addresses
                toEndpoints = [
                  {
                    matchLabels = {
                      "k8s:io.kubernetes.pod.namespace" = "kube-system";
                      "k8s:k8s-app" = "kube-dns";
                    };
                  }
                ];
                toPorts = [
                  {
                    ports = [
                      {
                        port = "53";
                        protocol = "ANY";
                      }
                    ];
                    rules.dns = [ { matchPattern = "*"; } ];
                  }
                ];
              }
              {
                toFQDNs = map (matchName: { inherit matchName; }) (flakeInputHosts ++ [ "cache.nixos.org" ]);
                toPorts = [
                  {
                    ports = [
                      {
                        port = "443";
                        protocol = "TCP";
                      }
                    ];
                  }
                ];
              }
            ];
          };
        }
      ];
    })

    (lib.mkIf (cfg.enable && isNode) {
      assertions = [
        {
          assertion = cfg.gatewayAddress != "";
          message = "my.k8s.agentSandbox.gatewayAddress must be set on ${cfg.node}";
        }
      ];

      # Imported by k3s at start and on every switch that changes it
      services.k3s.images = [ image ];
      environment.systemPackages = [ sandboxOmp ];
      # omp tool `sandbox_task`: the same, callable by omp sessions of this user
      home-manager.users.${user}.home.file.".omp/agent/tools/sandbox_task.ts".source = ./sandbox-task.ts;

      # Broker and gateway run as the user who owns ~/.omp (and its logins)
      systemd.user.services.omp-auth-broker = {
        description = "omp auth broker for the agent sandbox";
        unitConfig.ConditionUser = user;
        wantedBy = [ "default.target" ];
        serviceConfig = {
          ExecStart = "${lib.getExe omp} auth-broker serve --bind 127.0.0.1:${toString brokerPort}";
          Restart = "on-failure";
          RestartSec = 10;
          # On stop it waits up to 125 s for an in-flight OAuth refresh to be saved
          TimeoutStopSec = 130;
        };
      };

      systemd.user.services.omp-auth-gateway = {
        description = "omp auth gateway for the agent sandbox";
        requires = [ "omp-auth-broker.service" ];
        after = [ "omp-auth-broker.service" ];
        wantedBy = [ "default.target" ];
        unitConfig = {
          ConditionUser = user;
          ConditionPathExists = "%h/.omp/agent-sandbox/client.token";
        };
        environment.OMP_AUTH_BROKER_URL = "http://127.0.0.1:${toString brokerPort}";
        serviceConfig = {
          ExecStartPre = lib.getExe writeClients;
          ExecStart = "${lib.getExe omp} auth-gateway serve --bind ${cfg.gatewayAddress}:${toString cfg.gatewayPort} --clients %h/.omp/agent-sandbox/clients.json";
          # The address may not be up yet right after login
          Restart = "on-failure";
          RestartSec = 10;
        };
      };
    })
  ];
}
