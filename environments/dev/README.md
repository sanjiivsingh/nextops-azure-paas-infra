# `dev` Environment

Active **NextOps Industrial** landing zone environment deployed to **Central India** (`rg-nextops-dev-01`).

## Resource Inventory

| Component | Terraform Key / Resource | Azure Name | Details |
| :--- | :--- | :--- | :--- |
| **Resource Group** | `module.resource_group` | `rg-nextops-dev-01` | Region: `centralindia` |
| **Hub VNet** | `hubvnet` | `vnet-nextops-dev-hub01` | `10.125.0.0/16`, peered with spoke |
| **Spoke VNet** | `spokevnet1` | `vnet-nextops-dev-spk01` | `10.126.0.0/16`, peered with hub |
| **Frontend Subnet** | `frontend-subnet` | `subnet-nextops-dev-fe01` | `10.126.1.0/24` |
| **Backend Subnet** | `backend-subnet` | `subnet-nextops-dev-be01` | `10.126.2.0/24`, delegated to `Microsoft.Web/serverFarms` |
| **Database Subnet** | `database-subnet` | `subnet-nextops-dev-pg01` | `10.126.3.0/24`, delegated to `Microsoft.DBforPostgreSQL/flexibleServers` |
| **VM Subnet** | `vm-subnet` | `subnet-nextops-dev-vm01` | `10.126.4.0/24` |
| **Jumpbox / Ingestion VM** | `linux_vm_01` | `vm-nextops-lin01` | `Standard_D2s_v5`, Ubuntu 22.04 LTS, Public IP, NSG SSH `:22` |
| **Frontend Nginx VM** | `linux_vm_02` | `vm-nextops-lin02` | `Standard_D2s_v5`, Ubuntu 22.04 LTS, Public IP, NSG SSH `:22` + HTTP `:80` |
| **Private DNS Zone** | `pvt_dns_zone_1` | `nextops-psqlflexibleserver.postgres.database.azure.com` | Linked to `vnet-nextops-dev-spk01` |
| **PostgreSQL Server** | `psql-server` | `nextops-dev-psql-db` | PostgreSQL 16, `GP_Standard_D2s_v3`, 32 GB `P4`, private access only |
| **Backend Web App** | `backend_webapp` | `nextops-be` | ASP `asp-linux-webapp-backend` (`B1`), Python `3.12`, `uvicorn`, VNet-integrated |

## State & Pipeline Integration

- [`backend.tf`](./backend.tf) declares an empty `backend "azurerm" {}` block, populated at runtime by [`nextops-infra-pipeline.yml`](../../nextops-infra-pipeline.yml) (`rgforstate` / `astorageforstate` / `acontainerforstate` / `dev.nextops.terraform.tfstate`).
- After `terraform apply`, the pipeline exports `vm1_public_ip`, `vm2_public_ip`, `psql_endpoint`, and `backend_webapp_url` into `deployment-details.json` to drive the data ingestion, backend, and frontend pipelines.

## Outputs

- `postgreSQL_fqdn`: FQDN of `nextops-dev-psql-db`
- `vm_public_ip`: Public IP addresses of `vm-nextops-lin01` and `vm-nextops-lin02`
- `webapp`: Default HTTPS hostname for `nextops-be`
- `resource_group_output`: Provisioned resource group name (`rg-nextops-dev-01`)
