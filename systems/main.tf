locals {
  # Kubernetes 1.37.0, the version that belongs to kind 0.33.0
  node_image = "kindest/node:v1.37.0@sha256:a1ed56cfb0e7b93589bdf97c8cd566405a265939e3620fc4f5de89adff580ae5"

  # Empty, or the one file with the sign-in to the image store.
  registry_login = var.registry_login == "" ? [] : [var.registry_login]
}

resource "kind_cluster" "system" {
  name            = var.name
  node_image      = local.node_image
  wait_for_ready  = true
  kubeconfig_path = "${path.root}/${var.name}.kubeconfig"

  kind_config {
    kind        = "Cluster"
    api_version = "kind.x-k8s.io/v1alpha4"

    containerd_config_patches = var.restricted_host ? [
      <<-TOML
      [plugins."io.containerd.cri.v1.runtime"]
        restrict_oom_score_adj = true
      TOML
    ] : []

    node {
      role = "control-plane"

      kubeadm_config_patches = concat(var.restricted_host ? [
        <<-YAML
        kind: KubeletConfiguration
        failCgroupV1: false
        YAML
        ] : [], [
        # A lost machine is noticed after 20 seconds and not after 50. The machines have to report twice as often for that.
        <<-YAML
        kind: KubeletConfiguration
        nodeLeaseDurationSeconds: 20
        YAML
        ,
        # The cluster knows GitHub's signature. runtime-config and enable-hostpath-provisioner are there anyway and would be
        # lost if they did not stand here again.
        <<-YAML
        kind: ClusterConfiguration
        apiServer:
          extraArgs:
            - {name: runtime-config, value: ""}
            - {name: authentication-config, value: /etc/kubernetes/github/authentication.yaml}
            # What ran on a lost machine is started somewhere else after 20 seconds and not after five minutes.
            - {name: default-unreachable-toleration-seconds, value: "20"}
            - {name: default-not-ready-toleration-seconds, value: "20"}
          extraVolumes:
            - {name: github, hostPath: /etc/kubernetes/github, mountPath: /etc/kubernetes/github, readOnly: true, pathType: Directory}
        controllerManager:
          extraArgs:
            - {name: enable-hostpath-provisioner, value: "true"}
            - {name: node-monitor-grace-period, value: 20s}
        YAML
      ])

      extra_mounts {
        host_path      = abspath("${path.root}/${var.sign_in}")
        container_path = "/etc/kubernetes/github"
        read_only      = true
      }

      # The gateway listens on this port on every machine. Visitors come in through the one that is
      # never switched off in a drill.
      extra_port_mappings {
        container_port = 30080
        host_port      = var.port
      }

      dynamic "extra_mounts" {
        for_each = local.registry_login
        content {
          host_path      = extra_mounts.value
          container_path = "/var/lib/kubelet/config.json"
          read_only      = true
        }
      }
    }

    dynamic "node" {
      for_each = range(var.workers)
      content {
        role = "worker"

        dynamic "extra_mounts" {
          for_each = var.disks == "" ? [] : ["${abspath(var.disks)}/${node.value + 1}"]
          content {
            host_path      = extra_mounts.value
            container_path = "/var/local-path-provisioner"
          }
        }

        dynamic "extra_mounts" {
          for_each = local.registry_login
          content {
            host_path      = extra_mounts.value
            container_path = "/var/lib/kubelet/config.json"
            read_only      = true
          }
        }
      }
    }
  }
}

provider "helm" {
  kubernetes = {
    host                   = kind_cluster.system.endpoint
    client_certificate     = kind_cluster.system.client_certificate
    client_key             = kind_cluster.system.client_key
    cluster_ca_certificate = kind_cluster.system.cluster_ca_certificate
  }
}

# Terraform installs Argo CD and tells it where to look. Everything else in the cluster comes from Git.
resource "helm_release" "argo_cd" {
  name             = "argocd"
  namespace        = "argocd"
  create_namespace = true
  chart            = "${path.root}/../parts/argo-cd"
  timeout          = 600
}

resource "helm_release" "start" {
  name      = "start"
  namespace = "argocd"
  chart     = "${path.root}/start"

  values = [yamlencode({
    system     = var.name
    repository = var.repository
    revision   = var.revision
  })]

  depends_on = [helm_release.argo_cd]
}
