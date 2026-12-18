# Users, organizations and teams in Forgejo, declared here and applied by a Job
# (forgejo-provision.sh). The spec holds no secrets: SSH keys are public, and
# passwords and tokens are made in the cluster. Agent tokens end up in Secrets in
# the forgejo namespace, one per user and token name:
#   kubectl -n forgejo get secret forgejo-token-<user>-<name> -o jsonpath='{.data.token}' | base64 -d
#
# Additive only: removing a user, org, team, member or key here leaves it in
# Forgejo (delete or deactivate it there). The Job runs again whenever the spec
# or the script changes (its name carries their hash).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.k8s.forgejo;
  gw = config.my.k8s.gateway;
  isServer = config.my.k8s.k3s.enable && config.my.k8s.k3s.role == "server";
  inherit (lib) mkOption types;

  scopes =
    lib.concatMap
      (s: [
        "read:${s}"
        "write:${s}"
      ])
      (
        lib.splitString " " "activitypub admin issue misc notification organization package repository user"
      );

  userType = types.submodule (
    { name, ... }:
    {
      options = {
        fullName = mkOption {
          type = types.str;
          default = name;
        };
        email = mkOption {
          type = types.str;
          default = "${name}@noreply.${cfg.host}";
          defaultText = lib.literalExpression ''"''${name}@noreply.''${host}"'';
          description = "Also the address agents commit with, so commits link to the account.";
        };
        sshKeys = mkOption {
          type = types.listOf types.str;
          default = [ ];
          description = "Public keys only.";
        };
        tokens = mkOption {
          type = types.attrsOf (
            types.submodule {
              options.scopes = mkOption { type = types.nonEmptyListOf (types.enum scopes); };
            }
          );
          default = { };
          description = "Access tokens, kept in Secret forgejo-token-<user>-<name>.";
        };
      };
    }
  );

  teamType = types.submodule {
    options = {
      description = mkOption {
        type = types.str;
        default = "";
      };
      permission = mkOption {
        type = types.enum [
          "read"
          "write"
          "admin"
        ];
        default = "write";
        description = "Ignored for Owners, which always has full access.";
      };
      includesAllRepositories = mkOption {
        type = types.bool;
        default = true;
      };
      canCreateOrgRepo = mkOption {
        type = types.bool;
        default = false;
      };
      members = mkOption {
        type = types.listOf types.str;
        default = [ ];
        description = "Any existing users, declared here or not.";
      };
    };
  };

  orgType = types.submodule (
    { name, ... }:
    {
      options = {
        fullName = mkOption {
          type = types.str;
          default = name;
        };
        visibility = mkOption {
          type = types.enum [
            "public"
            "limited"
            "private"
          ];
          default = "private";
        };
        owner = mkOption {
          type = types.str;
          default = cfg.admin.username;
          defaultText = lib.literalExpression "config.my.k8s.forgejo.admin.username";
          description = "Creates the org and starts out in its Owners team.";
        };
        teams = mkOption {
          type = types.attrsOf teamType;
          default = { };
        };
      };
    }
  );

  spec = {
    users = lib.mapAttrsToList (name: u: {
      inherit name;
      inherit (u) fullName email sshKeys;
      tokens = lib.mapAttrsToList (n: t: {
        name = n;
        inherit (t) scopes;
      }) u.tokens;
    }) cfg.users;
    orgs = lib.mapAttrsToList (name: o: {
      inherit name;
      inherit (o) fullName visibility owner;
      teams = lib.mapAttrsToList (n: t: { name = n; } // t) o.teams;
    }) cfg.orgs;
  };

  script = pkgs.writeShellApplication {
    name = "forgejo-provision";
    runtimeInputs = with pkgs; [
      kubectl
      curl
      jq
      coreutils
      gawk
      gnugrep
    ];
    text = builtins.readFile ./forgejo-provision.sh;
  };

  # Tag = output hash; imported into k3s on this node, never pulled
  image = pkgs.dockerTools.buildLayeredImage {
    name = "localhost/forgejo-provision";
    contents = [ script ];
    config.Cmd = [ "${script}/bin/forgejo-provision" ];
  };

  specJSON = builtins.toJSON spec;
  run = builtins.substring 0 10 (builtins.hashString "sha256" (specJSON + image.imageTag));
  ns = "forgejo";
  sa = "forgejo-provision";
in
{
  options.my.k8s.forgejo = {
    users = mkOption {
      type = types.attrsOf userType;
      default = { };
      description = "Forgejo accounts (agents, bots). Created with a random password nobody knows.";
    };
    orgs = mkOption {
      type = types.attrsOf orgType;
      default = { };
    };
  };

  config = lib.mkIf (cfg.enable && isServer && (cfg.users != { } || cfg.orgs != { })) {
    services.k3s.images = [ image ];

    services.k3s.manifests.forgejo-provision.content = [
      {
        apiVersion = "v1";
        kind = "ServiceAccount";
        metadata = {
          name = sa;
          namespace = ns;
        };
      }
      {
        # Exec into Forgejo for the admin CLI, and its own Secrets
        apiVersion = "rbac.authorization.k8s.io/v1";
        kind = "Role";
        metadata = {
          name = sa;
          namespace = ns;
        };
        rules = [
          {
            apiGroups = [ "apps" ];
            resources = [ "deployments" ];
            verbs = [
              "get"
              "list"
              "watch"
            ];
          }
          {
            apiGroups = [ "" ];
            resources = [ "pods" ];
            verbs = [
              "get"
              "list"
            ];
          }
          {
            apiGroups = [ "" ];
            resources = [ "pods/exec" ];
            verbs = [ "create" ];
          }
          {
            apiGroups = [ "" ];
            resources = [ "secrets" ];
            verbs = [
              "get"
              "create"
              "patch"
            ];
          }
        ];
      }
      {
        apiVersion = "rbac.authorization.k8s.io/v1";
        kind = "RoleBinding";
        metadata = {
          name = sa;
          namespace = ns;
        };
        roleRef = {
          apiGroup = "rbac.authorization.k8s.io";
          kind = "Role";
          name = sa;
        };
        subjects = [
          {
            kind = "ServiceAccount";
            name = sa;
            namespace = ns;
          }
        ];
      }
      {
        apiVersion = "batch/v1";
        kind = "Job";
        metadata = {
          name = "forgejo-provision-${run}";
          namespace = ns;
        };
        spec = {
          backoffLimit = 4;
          template.spec = {
            serviceAccountName = sa;
            restartPolicy = "Never";
            nodeSelector."kubernetes.io/hostname" = gw.node; # where the image is imported
            securityContext = {
              runAsNonRoot = true;
              runAsUser = 65534;
              runAsGroup = 65534;
            };
            containers = [
              {
                name = "provision";
                image = "${image.imageName}:${image.imageTag}";
                imagePullPolicy = "Never";
                env = [
                  {
                    name = "SPEC";
                    value = specJSON;
                  }
                  {
                    name = "HOST";
                    value = cfg.host;
                  }
                  {
                    name = "HOME";
                    value = "/tmp";
                  }
                ];
                securityContext = {
                  allowPrivilegeEscalation = false;
                  readOnlyRootFilesystem = true;
                  capabilities.drop = [ "ALL" ];
                };
                volumeMounts = [
                  {
                    name = "tmp";
                    mountPath = "/tmp";
                  }
                ];
              }
            ];
            volumes = [
              {
                name = "tmp";
                emptyDir = { };
              }
            ];
          };
        };
      }
    ];
  };
}
