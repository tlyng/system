-- Kubernetes manifests: schema validation and completion in yamlls for the
-- usual manifest locations (SchemaStore already covers kustomization, Chart.yaml,
-- GitHub workflows, ...).
return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        yamlls = {
          settings = {
            yaml = {
              schemas = {
                kubernetes = {
                  "k8s/**/*.yaml",
                  "kubernetes/**/*.yaml",
                  "manifests/**/*.yaml",
                  "deploy/**/*.yaml",
                  "clusters/**/*.yaml",
                  "apps/**/*.yaml",
                  "infrastructure/**/*.yaml",
                  "*.k8s.yaml",
                },
              },
            },
          },
        },
      },
    },
  },
}
