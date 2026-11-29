variable "name" {
  description = "Cluster name. Starts with a letter, lowercase letters, digits and hyphens, ends with a letter or digit, at most 40 characters (the GKE limit)."
  type        = string
  validation {
    condition     = can(regex("^[a-z]([-a-z0-9]{0,38}[a-z0-9])?$", var.name))
    error_message = "name must match ^[a-z]([-a-z0-9]{0,38}[a-z0-9])?$ (at most 40 characters)."
  }
}

variable "context" {
  description = "Deployment context used for naming, tagging and environment-dependent defaults."
  type = object({
    organization = string
    environment  = string
    application  = string
    component    = optional(string)
    owner        = string
    cost_center  = string
    extra_tags   = optional(map(string), {})
  })
  validation {
    condition     = contains(["dev", "staging", "prod", "test", "shared"], var.context.environment)
    error_message = "context.environment must be one of dev, staging, prod, test, shared."
  }
}

variable "project_id" {
  description = "ID of the GCP project that hosts the cluster."
  type        = string
}

variable "create" {
  description = "Whether to create any resources. Set false to create nothing."
  type        = bool
  default     = true
}

variable "region" {
  description = "Region of the regional cluster."
  type        = string
}

variable "network" {
  description = "VPC placement: network name, subnetwork name and the names of the subnetwork's secondary ranges for pods and services."
  type = object({
    name                = string
    subnet_name         = string
    pods_range_name     = string
    services_range_name = string
  })
}

variable "master_cidr" {
  description = "RFC1918 /28 range for the control plane's private network. Must not overlap any subnet or secondary range."
  type        = string
  default     = "172.16.0.0/28"
  validation {
    condition     = can(regex("^[0-9]{1,3}(\\.[0-9]{1,3}){3}/28$", var.master_cidr)) && can(cidrhost(var.master_cidr, 0))
    error_message = "master_cidr must be a valid IPv4 CIDR block with a /28 prefix."
  }
}

variable "authorized_networks" {
  description = "CIDR blocks allowed to reach the public control plane endpoint. Empty means no external access to the public endpoint; add CIDRs to allow."
  type = list(object({
    cidr_block   = string
    display_name = string
  }))
  default = []
}

variable "dns_endpoint_external_access" {
  description = "Let people and pipelines outside the VPC reach the control plane through its DNS endpoint. Access is checked by IAM (the caller needs a role such as roles/container.developer), so no IP allow list is needed. Use it for kubectl from CI or a laptop; leave false when the cluster is reached only from inside the VPC."
  type        = bool
  default     = false
}

variable "release_channel" {
  description = "GKE release channel: RAPID, REGULAR or STABLE."
  type        = string
  default     = "REGULAR"
  validation {
    condition     = contains(["RAPID", "REGULAR", "STABLE"], var.release_channel)
    error_message = "release_channel must be one of RAPID, REGULAR, STABLE."
  }
}

variable "datapath_provider" {
  description = "Cluster datapath: ADVANCED_DATAPATH (Dataplane V2, the default), LEGACY_DATAPATH or DATAPATH_PROVIDER_UNSPECIFIED (both select the IPTables-based kube-proxy). Changing it forces cluster replacement, so match the existing cluster when adopting one by import."
  type        = string
  default     = "ADVANCED_DATAPATH"
  validation {
    condition     = contains(["ADVANCED_DATAPATH", "LEGACY_DATAPATH", "DATAPATH_PROVIDER_UNSPECIFIED"], var.datapath_provider)
    error_message = "datapath_provider must be one of ADVANCED_DATAPATH, LEGACY_DATAPATH, DATAPATH_PROVIDER_UNSPECIFIED."
  }
}

variable "node_pools" {
  description = "Node pools keyed by pool name. Autoscaling between min_count and max_count per zone; spot selects Spot VMs. Secure Boot is on per pool unless enable_secure_boot is set false for that pool."
  type = map(object({
    machine_type       = optional(string, "e2-standard-4")
    min_count          = optional(number, 1)
    max_count          = optional(number, 5)
    disk_size_gb       = optional(number, 100)
    spot               = optional(bool, false)
    enable_secure_boot = optional(bool, true)
    labels             = optional(map(string), {})
    taints = optional(list(object({
      key    = string
      value  = string
      effect = string
    })), [])
  }))
  validation {
    condition     = length(var.node_pools) > 0
    error_message = "node_pools must define at least one pool because the default node pool is removed."
  }
  validation {
    condition     = alltrue([for p in var.node_pools : p.min_count >= 0 && p.min_count <= p.max_count])
    error_message = "Each node pool needs 0 <= min_count <= max_count."
  }
  validation {
    condition     = alltrue([for p in var.node_pools : alltrue([for t in p.taints : contains(["NO_SCHEDULE", "PREFER_NO_SCHEDULE", "NO_EXECUTE"], t.effect)])])
    error_message = "Taint effect must be one of NO_SCHEDULE, PREFER_NO_SCHEDULE, NO_EXECUTE."
  }
}

variable "remove_default_node_pool" {
  description = "Remove the default node pool GKE creates with the cluster so that all capacity comes from node_pools. Set false only to adopt a cluster that still has its default pool."
  type        = bool
  default     = true
}

variable "enable_workload_identity" {
  description = "Enable GKE Workload Identity with the project pool <project_id>.svc.id.goog."
  type        = bool
  default     = true
}

variable "maintenance_window" {
  description = "Recurring maintenance window as RFC3339 start and end timestamps plus an RFC5545 recurrence rule. Default: weekly, Saturday and Sunday 02:00-08:00 UTC (GKE requires at least 48 hours of availability per 32 days)."
  type = object({
    start_time = string
    end_time   = string
    recurrence = string
  })
  default = {
    start_time = "2026-01-03T02:00:00Z"
    end_time   = "2026-01-03T08:00:00Z"
    recurrence = "FREQ=WEEKLY;BYDAY=SA,SU"
  }
}

variable "deletion_protection" {
  description = "Whether Terraform may destroy the cluster. Null (the default) turns it on when context.environment is prod and off otherwise; true or false overrides that rule."
  type        = bool
  default     = null
  nullable    = true
}

variable "labels" {
  description = "Labels merged onto the cluster, applied last."
  type        = map(string)
  default     = {}
}
