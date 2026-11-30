
# ==============================================================================
# 01. PROJECT CONFIGURATION
# ==============================================================================

variable "project" {
  type        = string
  description = "Name of the project"
}

variable "environment" {
  type        = string
  description = "Deployment environment (dev, test, staging, prod)"
}

variable "location" {
  type        = string
  description = "Azure region where resources will be deployed"
}

variable "tags" {
  type        = map(any)
  description = "Common tags to be applied to Azure resources"
}

variable "database_name" {
  description = "Name of the application database"
}


# ==============================================================================
# 02. CORE INFRASTRUCTURE - RESOURCE GROUPS
# ==============================================================================

variable "resource_groups" {
  description = "Configuration for Azure Resource Groups"

  type = map(object({
    name_suffix = string
  }))
}


# ==============================================================================
# 03. NETWORKING CONFIGURATION - HUB & SPOKE
# ==============================================================================

# ------------------------------------------------------------------------------
# 03.1 Virtual Network Configuration
# ------------------------------------------------------------------------------

variable "virtual_network_config" {
  description = "Configuration for Hub and Spoke Virtual Networks"

  type = map(object({
    name_suffix     = string
    rg_key          = string
    address_space   = list(string)
    peering_enabled = optional(bool, false)
    remote_vnet_key = optional(string, null)
  }))
}


# ------------------------------------------------------------------------------
# 03.2 Subnet Configuration
# ------------------------------------------------------------------------------

variable "subnet_config" {
  description = "Configuration for Virtual Network Subnets"

  type = map(object({
    name_suffix                       = string
    rg_key                            = string
    vnet_key                          = string
    dedicated_subnet                  = optional(bool, false)
    subnet_num                        = number
    subnet_prefix                     = number
    private_endpoint_network_policies = optional(string, "Disabled")
    delegation_enabled                = optional(bool, false)
    delegation_service                = optional(string, null)
  }))
}


# ==============================================================================
# 04. COMPUTE CONFIGURATION - VIRTUAL MACHINES
# ==============================================================================

variable "virtual_machines_config" {
  description = "Configuration for Windows and Linux Virtual Machines"

  type = map(object({
    vm_os                 = string
    vm_name_suffix        = string
    vm_size               = string
    rg_key                = string
    subnet_key            = string
    priority              = optional(string, "Regular")
    eviction_policy       = optional(string)
    max_bid_price         = optional(number)
    public_ip_enabled     = optional(bool, false)
    authentication_method = optional(string, "password")

    # Network Security Group Rules
    nsg_rules = map(object({
      name                   = string
      priority               = number
      direction              = string
      access                 = string
      protocol               = string
      destination_port_range = optional(string)
    }))
  }))
}


# ==============================================================================
# 05. SECURITY CONFIGURATION - AZURE KEY VAULT
# ==============================================================================

variable "key_vault_details" {
  description = "Configuration for Azure Key Vault and secret references"

  type = object({
    key_vault_name      = string
    resource_group_name = string

    secrets = object({
      vm_username = string
      vm_password = string
    })
  })
}


# ==============================================================================
# 06. DATABASE NETWORKING - PRIVATE DNS ZONES
# ==============================================================================

variable "private_dns_zone" {
  description = "Configuration for Azure Private DNS Zones and VNet Links"

  type = map(object({
    name_suffix       = string
    rg_key            = string
    vnet_link_enabled = optional(bool, false)
    vnet_key          = optional(string, null)
  }))
}


# ==============================================================================
# 07. DATABASE CONFIGURATION - POSTGRESQL FLEXIBLE SERVER
# ==============================================================================

variable "postgresql_flexible_server" {
  description = "Configuration for Azure Database for PostgreSQL Flexible Server"

  type = map(object({
    name_suffix                   = string
    rg_key                        = string
    version                       = string
    subnet_key                    = string
    private_dns_zone_key          = string
    public_network_access_enabled = optional(bool, false)
    login_thru_this_pc            = optional(string, "yes")
  }))
}


# ==============================================================================
# 08. APPLICATION CONFIGURATION - AZURE WEB APPS
# ==============================================================================

variable "webapp_config" {
  description = "Configuration for Azure App Service Web Applications"

  type = map(object({
    asp_name              = string
    os_type               = string
    sku_name              = string
    name                  = string
    rg_key                = string
    app_type              = string
    runtime_version       = string
    public_network_access = optional(bool, true)
    delegated_subnet_key  = optional(string, null)
    startup_command       = optional(string, "")
  }))
}


# ==============================================================================
# 09. INFRASTRUCTURE DEPLOYMENT CONTROL PANEL
# ==============================================================================
# Enable or disable individual infrastructure modules.
# true  = Create infrastructure
# false = Skip infrastructure creation

# ------------------------------------------------------------------------------
# 09.1 Core Infrastructure
# ------------------------------------------------------------------------------

variable "create_resource_groups" {
  description = "Enable or disable Resource Group creation"
  type        = bool
  default     = true
}


# ------------------------------------------------------------------------------
# 09.2 Networking Infrastructure
# ------------------------------------------------------------------------------

variable "create_hub_spoke_network" {
  description = "Enable or disable Hub and Spoke Network creation"
  type        = bool
  default     = true
}


# ------------------------------------------------------------------------------
# 09.3 Compute Infrastructure
# ------------------------------------------------------------------------------

variable "create_virtual_machines" {
  description = "Enable or disable Virtual Machine creation"
  type        = bool
  default     = true
}


# ------------------------------------------------------------------------------
# 09.4 Database Networking
# ------------------------------------------------------------------------------

variable "create_private_dns_zones" {
  description = "Enable or disable Private DNS Zone creation"
  type        = bool
  default     = true
}


# ------------------------------------------------------------------------------
# 09.5 Database Infrastructure
# ------------------------------------------------------------------------------

variable "create_postgresql" {
  description = "Enable or disable PostgreSQL Flexible Server creation"
  type        = bool
  default     = true
}


# ------------------------------------------------------------------------------
# 09.6 Application Infrastructure
# ------------------------------------------------------------------------------

variable "create_webapps" {
  description = "Enable or disable Azure Web App creation"
  type        = bool
  default     = true
}
