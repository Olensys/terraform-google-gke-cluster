# terraform-google-gke-cluster

Private GKE cluster with Workload Identity, shielded nodes, release channel and node pools from a map

## Opinions

- Private nodes (`enable_private_nodes = true`) with a public control plane endpoint (`enable_private_endpoint = false`) reachable only from `authorized_networks` (an empty list means no external access; `gcp_public_cidrs_access_enabled = false` guarantees the authorized-networks block is always rendered); the DNS endpoint stays closed to external traffic unless `dns_endpoint_external_access` is true. Then `kubectl` works from outside the VPC with an IAM check and no IP allow list.
- Shielded nodes, `COS_CONTAINERD` images, auto-upgrade and auto-repair on every node pool. Secure Boot is on per pool as a secure default; a pool opts out with `enable_secure_boot = false`.
- Dataplane V2 (`datapath_provider = "ADVANCED_DATAPATH"`) by default; the legacy network policy addon is off. Changing the datapath forces cluster replacement, so an adopted cluster must keep whatever it already runs.
- Regional cluster; the default node pool is removed (`remove_default_node_pool = true`) and all capacity comes from `node_pools`.
- Workload Identity with the project pool `<project_id>.svc.id.goog` unless `enable_workload_identity = false`.
- Logging of `SYSTEM_COMPONENTS` and `WORKLOADS`; monitoring of `SYSTEM_COMPONENTS` (the GA provider and GKE 1.24+ reject `WORKLOADS` monitoring).
- Horizontal pod autoscaling and HTTP load balancing addons on.
- `deletion_protection` follows the environment when left null: on when `context.environment` is `prod`, off otherwise. Set it to `true` or `false` to override the rule.
- Weekly maintenance window Saturday and Sunday 02:00-08:00 UTC by default (GKE requires at least 48 hours of availability per 32 days).
- `context.extra_tags` keys and values are normalised to valid GCP label syntax (lowercase, `[^a-z0-9_-]` → `-`, 63 chars); `labels` are applied verbatim and win.

## Adopting an existing cluster

To bring an existing cluster under this module with `import` blocks and no replacement, match the values the cluster already has: `datapath_provider`, `remove_default_node_pool` (`false` if the default pool still exists), `enable_secure_boot` per pool and `deletion_protection`. Every one of these defaults to the opinion above, so a cluster created by this module needs none of them.

## Provider requirement

The upstream module requires `google >= 7.39.0`, so this module constrains the provider to `>= 7.39, < 8.0` rather than the library-wide `>= 6.0`.

## Usage

```hcl
module "naming" {
  source  = "git::https://github.com/Olensys/terraform-null-naming.git?ref=v1.0.1"
  context = var.context
}

module "this" {
  source = "git::https://github.com/Olensys/terraform-google-gke-cluster.git?ref=v1.1.0"

  name       = module.naming.name
  project_id = "my-project"
  region     = "us-central1"
  context = var.context

  network = {
    name                = "my-network"
    subnet_name         = "my-subnet"
    pods_range_name     = "pods"
    services_range_name = "services"
  }

  node_pools = {
    default = { machine_type = "e2-standard-4", min_count = 1, max_count = 3 }
  }
  labels  = module.naming.labels
}
```

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.5.0 |
| <a name="requirement_google"></a> [google](#requirement\_google) | >= 7.39, < 8.0 |

## Providers

No providers.

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_this"></a> [this](#module\_this) | terraform-google-modules/kubernetes-engine/google//modules/private-cluster | 46.0.0 |

## Resources

No resources.

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_context"></a> [context](#input\_context) | Deployment context used for naming, tagging and environment-dependent defaults. | <pre>object({<br/>    organization = string<br/>    environment  = string<br/>    application  = string<br/>    component    = optional(string)<br/>    owner        = string<br/>    cost_center  = string<br/>    extra_tags   = optional(map(string), {})<br/>  })</pre> | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | Cluster name. Starts with a letter, lowercase letters, digits and hyphens, ends with a letter or digit, at most 40 characters (the GKE limit). | `string` | n/a | yes |
| <a name="input_network"></a> [network](#input\_network) | VPC placement: network name, subnetwork name and the names of the subnetwork's secondary ranges for pods and services. | <pre>object({<br/>    name                = string<br/>    subnet_name         = string<br/>    pods_range_name     = string<br/>    services_range_name = string<br/>  })</pre> | n/a | yes |
| <a name="input_node_pools"></a> [node\_pools](#input\_node\_pools) | Node pools keyed by pool name. Autoscaling between min\_count and max\_count per zone; spot selects Spot VMs. Secure Boot is on per pool unless enable\_secure\_boot is set false for that pool. | <pre>map(object({<br/>    machine_type       = optional(string, "e2-standard-4")<br/>    min_count          = optional(number, 1)<br/>    max_count          = optional(number, 5)<br/>    disk_size_gb       = optional(number, 100)<br/>    spot               = optional(bool, false)<br/>    enable_secure_boot = optional(bool, true)<br/>    labels             = optional(map(string), {})<br/>    taints = optional(list(object({<br/>      key    = string<br/>      value  = string<br/>      effect = string<br/>    })), [])<br/>  }))</pre> | n/a | yes |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | ID of the GCP project that hosts the cluster. | `string` | n/a | yes |
| <a name="input_region"></a> [region](#input\_region) | Region of the regional cluster. | `string` | n/a | yes |
| <a name="input_authorized_networks"></a> [authorized\_networks](#input\_authorized\_networks) | CIDR blocks allowed to reach the public control plane endpoint. Empty means no external access to the public endpoint; add CIDRs to allow. | <pre>list(object({<br/>    cidr_block   = string<br/>    display_name = string<br/>  }))</pre> | `[]` | no |
| <a name="input_create"></a> [create](#input\_create) | Whether to create any resources. Set false to create nothing. | `bool` | `true` | no |
| <a name="input_datapath_provider"></a> [datapath\_provider](#input\_datapath\_provider) | Cluster datapath: ADVANCED\_DATAPATH (Dataplane V2, the default), LEGACY\_DATAPATH or DATAPATH\_PROVIDER\_UNSPECIFIED (both select the IPTables-based kube-proxy). Changing it forces cluster replacement, so match the existing cluster when adopting one by import. | `string` | `"ADVANCED_DATAPATH"` | no |
| <a name="input_deletion_protection"></a> [deletion\_protection](#input\_deletion\_protection) | Whether Terraform may destroy the cluster. Null (the default) turns it on when context.environment is prod and off otherwise; true or false overrides that rule. | `bool` | `null` | no |
| <a name="input_dns_endpoint_external_access"></a> [dns\_endpoint\_external\_access](#input\_dns\_endpoint\_external\_access) | Let people and pipelines outside the VPC reach the control plane through its DNS endpoint. Access is checked by IAM (the caller needs a role such as roles/container.developer), so no IP allow list is needed. Use it for kubectl from CI or a laptop; leave false when the cluster is reached only from inside the VPC. | `bool` | `false` | no |
| <a name="input_enable_workload_identity"></a> [enable\_workload\_identity](#input\_enable\_workload\_identity) | Enable GKE Workload Identity with the project pool <project\_id>.svc.id.goog. | `bool` | `true` | no |
| <a name="input_labels"></a> [labels](#input\_labels) | Labels merged onto the cluster, applied last. | `map(string)` | `{}` | no |
| <a name="input_maintenance_window"></a> [maintenance\_window](#input\_maintenance\_window) | Recurring maintenance window as RFC3339 start and end timestamps plus an RFC5545 recurrence rule. Default: weekly, Saturday and Sunday 02:00-08:00 UTC (GKE requires at least 48 hours of availability per 32 days). | <pre>object({<br/>    start_time = string<br/>    end_time   = string<br/>    recurrence = string<br/>  })</pre> | <pre>{<br/>  "end_time": "2026-01-03T08:00:00Z",<br/>  "recurrence": "FREQ=WEEKLY;BYDAY=SA,SU",<br/>  "start_time": "2026-01-03T02:00:00Z"<br/>}</pre> | no |
| <a name="input_master_cidr"></a> [master\_cidr](#input\_master\_cidr) | RFC1918 /28 range for the control plane's private network. Must not overlap any subnet or secondary range. | `string` | `"172.16.0.0/28"` | no |
| <a name="input_release_channel"></a> [release\_channel](#input\_release\_channel) | GKE release channel: RAPID, REGULAR or STABLE. | `string` | `"REGULAR"` | no |
| <a name="input_remove_default_node_pool"></a> [remove\_default\_node\_pool](#input\_remove\_default\_node\_pool) | Remove the default node pool GKE creates with the cluster so that all capacity comes from node\_pools. Set false only to adopt a cluster that still has its default pool. | `bool` | `true` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_ca_certificate"></a> [ca\_certificate](#output\_ca\_certificate) | Base64-encoded cluster CA certificate. Null when create is false. |
| <a name="output_datapath_provider"></a> [datapath\_provider](#output\_datapath\_provider) | Datapath provider passed to the upstream module. Null when create is false. |
| <a name="output_deletion_protection"></a> [deletion\_protection](#output\_deletion\_protection) | Whether Terraform is prevented from destroying the cluster (on in prod unless deletion\_protection overrides it). Null when create is false. |
| <a name="output_dns_endpoint"></a> [dns\_endpoint](#output\_dns\_endpoint) | DNS name of the control plane endpoint, for kubectl through IAM. Reachable from outside the VPC only when dns\_endpoint\_external\_access is true. Null when create is false. |
| <a name="output_endpoint"></a> [endpoint](#output\_endpoint) | Public control plane endpoint. Null when create is false. |
| <a name="output_id"></a> [id](#output\_id) | Cluster ID (projects/<project>/locations/<region>/clusters/<name>). Null when create is false. |
| <a name="output_labels"></a> [labels](#output\_labels) | Labels applied to the cluster, with context.extra\_tags merged in. Null when create is false. |
| <a name="output_maintenance_config"></a> [maintenance\_config](#output\_maintenance\_config) | Maintenance window passed to the upstream module. Null when create is false. |
| <a name="output_name"></a> [name](#output\_name) | Cluster name. Null when create is false. |
| <a name="output_node_metadata"></a> [node\_metadata](#output\_node\_metadata) | Node metadata mode passed to the upstream module (GKE\_METADATA with Workload Identity, else UNSPECIFIED). Null when create is false. |
| <a name="output_node_pool_names"></a> [node\_pool\_names](#output\_node\_pool\_names) | Names of the node pools. Null when create is false. |
| <a name="output_node_pools_config"></a> [node\_pools\_config](#output\_node\_pools\_config) | Node pool list passed to the upstream module (all values are strings). Null when create is false. |
| <a name="output_private_cluster_config"></a> [private\_cluster\_config](#output\_private\_cluster\_config) | Private cluster settings passed to the upstream module. Null when create is false. |
| <a name="output_remove_default_node_pool"></a> [remove\_default\_node\_pool](#output\_remove\_default\_node\_pool) | Whether the default node pool is removed, as passed to the upstream module. Null when create is false. |
| <a name="output_self_link"></a> [self\_link](#output\_self\_link) | Relative resource path of the cluster. Null when create is false. |
| <a name="output_workload_identity_pool"></a> [workload\_identity\_pool](#output\_workload\_identity\_pool) | Workload Identity pool (<project>.svc.id.goog). Null when Workload Identity is disabled or create is false. |
<!-- END_TF_DOCS -->
