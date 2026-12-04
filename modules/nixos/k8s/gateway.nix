# Public ingress: Envoy Gateway (Gateway API) plus cert-manager with Let's Encrypt.
#
# One Gateway, "public" in envoy-gateway-system, on a fixed LAN IP the router forwards
# 80/443 to. Listener "http" (:80) redirects to HTTPS and carries ACME HTTP-01
# challenges. Each name in `hosts` gets its own HTTPS listener and certificate: no
# wildcard, since that needs DNS-01 and one.com has no API cert-manager can drive.
# Apps attach with an HTTPRoute whose parentRef is the Gateway and the HTTPS listener
# (sectionName "https-<host with dashes>"): without sectionName the route also binds
# to the plain-HTTP listener and serves there instead of redirecting.
{ config, lib, ... }:
let
  cfg = config.my.k8s.gateway;
  isServer = config.my.k8s.k3s.enable && config.my.k8s.k3s.role == "server";
  ns = "envoy-gateway-system";
  listenerName = host: "https-" + builtins.replaceStrings [ "." ] [ "-" ] host;

  issuer = name: server: {
    apiVersion = "cert-manager.io/v1";
    kind = "ClusterIssuer";
    metadata.name = name;
    spec.acme = {
      inherit server;
      privateKeySecretRef.name = "${name}-account";
      solvers = [
        {
          http01.gatewayHTTPRoute.parentRefs = [
            {
              name = "public";
              namespace = ns;
              kind = "Gateway";
              sectionName = "http";
            }
          ];
        }
      ];
    };
  };
in
{
  options.my.k8s.gateway = {
    enable = lib.mkEnableOption "Envoy Gateway + cert-manager ingress";
    address = lib.mkOption {
      type = lib.types.str;
      example = "10.0.1.240";
      description = "LoadBalancer IP of the gateway (from the Cilium pool); forward 80/443 here.";
    };
    node = lib.mkOption {
      type = lib.types.str;
      example = "ripper";
      description = "Node that runs the Envoy proxy (keeps client IPs with externalTrafficPolicy Local).";
    };
    issuer = lib.mkOption {
      type = lib.types.enum [
        "letsencrypt"
        "letsencrypt-staging"
      ];
      default = "letsencrypt";
      description = "ClusterIssuer for the Gateway's certificates (staging for testing: untrusted, no rate limits).";
    };
    hosts = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "git.tlyng.no" ];
      description = "Hostnames served over HTTPS, one listener and certificate each.";
    };
    tcpListeners = lib.mkOption {
      type = lib.types.attrsOf lib.types.port;
      default = { };
      example = {
        ssh = 22;
      };
      description = "Plain TCP listeners (name -> port) for TCPRoutes; forward the port to `address` too.";
    };
  };

  config = lib.mkIf (cfg.enable && isServer) {
    services.k3s.autoDeployCharts = {
      envoy-gateway = {
        name = "gateway-helm";
        repo = "oci://docker.io/envoyproxy/gateway-helm";
        version = "v1.10.0";
        hash = "sha256-D3LJBQwz26qzm4ZejLXtd/JjcgsiNo7aTOaHB3ZJ5lk=";
        targetNamespace = ns;
        createNamespace = true;
      };

      cert-manager = {
        name = "cert-manager";
        repo = "https://charts.jetstack.io";
        version = "v1.21.3";
        hash = "sha256-nsZ5OLKYHYszOvYbP89T4mtPb13rfM2j3k6hFrs3Ohc=";
        targetNamespace = "cert-manager";
        createNamespace = true;
        values = {
          crds.enabled = true;
          config = {
            apiVersion = "controller.config.cert-manager.io/v1alpha1";
            kind = "ControllerConfiguration";
            gatewayAPI.enabled = true; # issue certificates for Gateway listeners
          };
        };
      };
    };

    # Applied by k3s apart from the charts, retried until their CRDs exist
    services.k3s.manifests.gateway.content = [
      {
        apiVersion = "gateway.envoyproxy.io/v1alpha1";
        kind = "EnvoyProxy";
        metadata = {
          name = "public";
          namespace = ns;
        };
        spec.provider = {
          type = "Kubernetes";
          kubernetes = {
            envoyService = {
              annotations."lbipam.cilium.io/ips" = cfg.address;
              externalTrafficPolicy = "Local";
            };
            envoyDeployment.pod.nodeSelector."kubernetes.io/hostname" = cfg.node;
          };
        };
      }
      {
        apiVersion = "gateway.networking.k8s.io/v1";
        kind = "GatewayClass";
        metadata.name = "envoy";
        spec = {
          controllerName = "gateway.envoyproxy.io/gatewayclass-controller";
          parametersRef = {
            group = "gateway.envoyproxy.io";
            kind = "EnvoyProxy";
            name = "public";
            namespace = ns;
          };
        };
      }
      (issuer "letsencrypt" "https://acme-v02.api.letsencrypt.org/directory")
      (issuer "letsencrypt-staging" "https://acme-staging-v02.api.letsencrypt.org/directory")
      {
        apiVersion = "gateway.networking.k8s.io/v1";
        kind = "Gateway";
        metadata = {
          name = "public";
          namespace = ns;
          # cert-manager creates a Certificate per HTTPS listener from this
          annotations."cert-manager.io/cluster-issuer" = cfg.issuer;
        };
        spec = {
          gatewayClassName = "envoy";
          listeners = [
            {
              name = "http";
              protocol = "HTTP";
              port = 80;
              allowedRoutes.namespaces.from = "All";
            }
          ]
          ++ map (host: {
            name = listenerName host;
            protocol = "HTTPS";
            port = 443;
            hostname = host;
            tls = {
              mode = "Terminate";
              certificateRefs = [ { name = "${listenerName host}-tls"; } ];
            };
            allowedRoutes.namespaces.from = "All";
          }) cfg.hosts
          ++ lib.mapAttrsToList (name: port: {
            inherit name port;
            protocol = "TCP";
            allowedRoutes.namespaces.from = "All";
          }) cfg.tcpListeners;
        };
      }
      {
        # Plain HTTP -> HTTPS. cert-manager's challenge routes name the exact
        # host and path, so they take precedence over this catch-all.
        apiVersion = "gateway.networking.k8s.io/v1";
        kind = "HTTPRoute";
        metadata = {
          name = "https-redirect";
          namespace = ns;
        };
        spec = {
          parentRefs = [
            {
              name = "public";
              sectionName = "http";
            }
          ];
          rules = [
            {
              filters = [
                {
                  type = "RequestRedirect";
                  requestRedirect = {
                    scheme = "https";
                    statusCode = 301;
                  };
                }
              ];
            }
          ];
        };
      }
    ];
  };
}
