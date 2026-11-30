
# PostgreSQL Flexible Server Output
output "postgreSQL_fqdn" {
  value = {
    for k, v in var.postgresql_flexible_server :
    k => {
      psql_endpoint = module.postgresql_flexible_server[k].psql_output.fqdn
    }
    if var.create_postgresql
  }
}


# Virtual Machine Public IP Output
output "vm_public_ip" {
  value = {
    for key, value in var.virtual_machines_config : key => {
      vm_public_ip_address = value.public_ip_enabled == true ? try(
        module.virtual_machines[key].vm_public_ip_output[0].ip_address,
        null
      ) : null
    }
    if var.create_virtual_machines
  }
}


# Web App Output
output "webapp" {
  value = {
    for k, v in var.webapp_config :
    "${k}_url" => {
      webapp_local_hostname = module.webapp[k].webapp_url
    }
    if var.create_webapps
  }
}


# Resource Group Output
output "resource_group_output" {
  value = var.create_resource_groups ? {
    for k, v in var.resource_groups : k => {
      resource_group_name = module.resource_group[0].resource_group_output[k].name
    }
  } : {}
}
