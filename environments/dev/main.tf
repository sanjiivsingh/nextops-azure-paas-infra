
# ==============================================================================
# 01. CORE INFRASTRUCTURE - RESOURCE GROUPS
# ==============================================================================

# Conditionally create Resource Groups based on deployment configuration
module "resource_group" {
  count  = var.create_resource_groups ? 1 : 0
  source = "../../modules/resource group"

  resource_group_config = local.resource_groups
}


# ==============================================================================
# 02. NETWORKING INFRASTRUCTURE - HUB & SPOKE
# ==============================================================================

# Conditionally deploy Virtual Networks, Subnets and VNet Peerings
module "hubspokenetwork" {
  count  = var.create_hub_spoke_network ? 1 : 0
  source = "../../modules/hub and spoke network"

  virtual_network_config = local.virtual_networks
  subnet_config          = local.subnets
  vnet_peering_config    = local.vnet_peerings
}


# ==============================================================================
# 03. COMPUTE INFRASTRUCTURE - VIRTUAL MACHINES
# ==============================================================================

# Create multiple Virtual Machines using for_each
# Each VM receives its individual configuration from local.virtual_machine_config
module "virtual_machines" {
  source   = "../../modules/virtual machine"
  for_each = var.create_virtual_machines ? local.virtual_machine_config : {}

  virtual_machine_config = each.value
}


# ==============================================================================
# 04. DATABASE NETWORKING - PRIVATE DNS ZONES
# ==============================================================================

# Conditionally create Private DNS Zones and associated VNet links
module "private_dns_zone" {
  source   = "../../modules/private dns zone "
  for_each = var.create_private_dns_zones ? local.private_dns_zone_config : {}

  private_dns_zone_config = each.value
}


# ==============================================================================
# 05. DATABASE INFRASTRUCTURE - POSTGRESQL FLEXIBLE SERVER
# ==============================================================================

# Create PostgreSQL Flexible Server instances
# Depends on Private DNS Zone deployment
module "postgresql_flexible_server" {
  source   = "../../modules/database for postgreSQL "
  for_each = var.create_postgresql ? local.postgresql_flexible_server_config : {}

  postgresql_flexible_server_config = each.value

  # Ensure Private DNS Zone module is deployed first
  depends_on = [module.private_dns_zone]
}


# ==============================================================================
# 06. APPLICATION INFRASTRUCTURE - AZURE WEB APPS
# ==============================================================================

# Conditionally deploy multiple Web Apps
# Supports individual frontend and backend application configurations
module "webapp" {
  source   = "../../modules/webapp"
  for_each = var.create_webapps ? local.webapp_config : {}

  webapp_config = each.value
}
