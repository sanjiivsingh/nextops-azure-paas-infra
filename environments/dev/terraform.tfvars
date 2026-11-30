
# ==============================================================================
# PROJECT CONFIGURATION
# ==============================================================================

project       = "nextops"
environment   = "dev"
location      = "centralindia"
database_name = "nextops"


# ==============================================================================
# 01. INFRASTRUCTURE DEPLOYMENT CONTROL PANEL
# ==============================================================================
# Set true to create the respective infrastructure component.
# Set false to skip its creation.
#
# WARNING: Disabling an existing managed module can destroy its resources.

# Core Infrastructure
create_resource_groups   = true
create_hub_spoke_network = true

# Compute Infrastructure
create_virtual_machines = true
create_webapps          = false

# Database Infrastructure
create_private_dns_zones = false
create_postgresql        = false


# ==============================================================================
# 02. COMMON RESOURCE TAGS
# ==============================================================================

tags = {
  owner     = "infra team"
  managedBy = "Terraform"
}


# ==============================================================================
# 03. RESOURCE GROUP CONFIGURATION
# ==============================================================================

resource_groups = {
  rg1 = {
    name_suffix = "01"
  }
}


# ==============================================================================
# 04. NETWORKING CONFIGURATION - HUB & SPOKE
# ==============================================================================

# ------------------------------------------------------------------------------
# 04.1 Virtual Network Configuration
# ------------------------------------------------------------------------------

virtual_network_config = {

  hubvnet = {
    name_suffix   = "hub01"
    rg_key        = "rg1"
    address_space = ["10.125.0.0/16"]
  }

  spokevnet1 = {
    name_suffix     = "spk01"
    rg_key          = "rg1"
    address_space   = ["10.126.0.0/16"]

    # VNet Peering
    peering_enabled = true
    remote_vnet_key = "hubvnet"
  }
}


# ------------------------------------------------------------------------------
# 04.2 Subnet Configuration
# ------------------------------------------------------------------------------

subnet_config = {

  # Virtual Machine Subnet
  vm-subnet = {
    name_suffix      = "vm01"
    rg_key           = "rg1"
    vnet_key         = "spokevnet1"
    dedicated_subnet = false
    subnet_num       = 4
    subnet_prefix    = 24
  }

  # Frontend Subnet
  frontend-subnet = {
    name_suffix      = "fe01"
    rg_key           = "rg1"
    vnet_key         = "spokevnet1"
    dedicated_subnet = false
    subnet_num       = 1
    subnet_prefix    = 24
  }

  # Backend Subnet - App Service VNet Integration
  backend-subnet = {
    name_suffix        = "be01"
    rg_key             = "rg1"
    vnet_key           = "spokevnet1"
    dedicated_subnet   = false
    subnet_num         = 2
    subnet_prefix      = 24
    delegation_enabled = true
    delegation_service = "Microsoft.Web/serverFarms"
  }

  # Database Subnet - PostgreSQL Flexible Server
  database-subnet = {
    name_suffix        = "pg01"
    rg_key             = "rg1"
    vnet_key           = "spokevnet1"
    dedicated_subnet   = false
    subnet_num         = 3
    subnet_prefix      = 24
    delegation_enabled = true
    delegation_service = "Microsoft.DBforPostgreSQL/flexibleServers"
  }
}


# ==============================================================================
# 05. COMPUTE CONFIGURATION - VIRTUAL MACHINES
# ==============================================================================

virtual_machines_config = {

  # ----------------------------------------------------------------------------
  # Linux VM 01 - SSH Access
  # ----------------------------------------------------------------------------

  linux_vm_01 = {
    vm_os                  = "Linux"
    vm_name_suffix         = "lin01"
    vm_size                = "Standard_D2s_v5"
    rg_key                 = "rg1"
    subnet_key             = "vm-subnet"
    public_ip_enabled      = true

    # Authentication: password or ssh_key
    authentication_method  = "password"

    # Network Security Group Rules
    nsg_rules = {
      ssh = {
        name                   = "SSH"
        priority               = 300
        direction              = "Inbound"
        access                 = "Allow"
        protocol               = "Tcp"
        destination_port_range = "22"
      }
    }
  }


  # ----------------------------------------------------------------------------
  # Linux VM 02 - Frontend / HTTP Access
  # ----------------------------------------------------------------------------

  linux_vm_02 = {
    vm_os                  = "Linux"
    vm_name_suffix         = "lin02"
    vm_size                = "Standard_D2s_v5"
    rg_key                 = "rg1"
    subnet_key             = "frontend-subnet"
    public_ip_enabled      = true

    # Authentication: password or ssh_key
    authentication_method  = "password"

    # Network Security Group Rules
    nsg_rules = {
      ssh = {
        name                   = "SSH"
        priority               = 300
        direction              = "Inbound"
        access                 = "Allow"
        protocol               = "Tcp"
        destination_port_range = "22"
      }

      http = {
        name                   = "HTTP"
        priority               = 310
        direction              = "Inbound"
        access                 = "Allow"
        protocol               = "Tcp"
        destination_port_range = "80"
      }
    }
  }
}


# ==============================================================================
# 06. SECURITY CONFIGURATION - AZURE KEY VAULT
# ==============================================================================

key_vault_details = {
  key_vault_name      = "onepskv"
  resource_group_name = "rg-oneps-keyvault"

  # Existing Key Vault Secret Names
  secrets = {
    vm_username = "vm-username"
    vm_password = "vm-password"
  }
}


# ==============================================================================
# 07. DATABASE NETWORKING - PRIVATE DNS ZONE
# ==============================================================================

private_dns_zone = {

  pvt_dns_zone_1 = {
    name_suffix       = "psqlflexibleserver"
    rg_key            = "rg1"
    vnet_link_enabled = true
    vnet_key          = "spokevnet1"
  }
}


# ==============================================================================
# 08. DATABASE CONFIGURATION - POSTGRESQL FLEXIBLE SERVER
# ==============================================================================

postgresql_flexible_server = {

  psql-server = {
    name_suffix                   = "psql-db"
    rg_key                        = "rg1"
    version                       = "16"
    subnet_key                    = "database-subnet"
    private_dns_zone_key          = "pvt_dns_zone_1"

    # Network Access Configuration
    public_network_access_enabled = false

    # Allow access from the machine running Terraform?
    login_thru_this_pc            = "no"
  }
}


# ==============================================================================
# 09. APPLICATION CONFIGURATION - AZURE WEB APPS
# ==============================================================================

webapp_config = {

  # ---------------------------------------------------------------------------
  # Frontend Web App - Next.js / Node.js
  # ---------------------------------------------------------------------------

  # frontend_webapp = {
  #   asp_name              = "asp-linux-webapp-frontend"
  #   os_type               = "Linux"
  #   sku_name              = "B1"
  #   name                  = "nextops-dashboard"
  #   public_network_access = true
  #   rg_key                = "rg1"
  #   app_type              = "node"
  #   runtime_version       = "24-lts"
  #   startup_command       = "pm2 serve /home/site/wwwroot --no-daemon --spa"
  # }


  # ---------------------------------------------------------------------------
  # Backend Web App - Python / FastAPI
  # ---------------------------------------------------------------------------

  backend_webapp = {
    asp_name              = "asp-linux-webapp-backend"
    os_type               = "linux"
    sku_name              = "B1"
    name                  = "nextops-be"
    public_network_access = true

    # VNet Integration
    delegated_subnet_key  = "backend-subnet"

    rg_key                = "rg1"

    # Application Runtime
    app_type              = "python"
    runtime_version       = "3.12"
    startup_command       = "python -m uvicorn main:app --host 0.0.0.0 --port 8000"
  }
}
