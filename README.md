<div align="center">

# NextOps Azure PaaS Landing Zone & CI/CD Automation

**Production-ready Terraform Infrastructure-as-Code & 4-Pipeline Azure DevOps CI/CD Automation for the NextOps Industrial Digital Twin Platform**

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.5-7B42BC?style=flat-square&logo=terraform&logoColor=white)](https://www.terraform.io/)
[![Azure](https://img.shields.io/badge/Azure-Landing%20Zone-0078D4?style=flat-square&logo=microsoftazure&logoColor=white)](https://azure.microsoft.com/)
[![Azure Pipelines](https://img.shields.io/badge/Azure%20Pipelines-4%20YAML%20Pipelines-2560E0?style=flat-square&logo=azuredevops&logoColor=white)](https://azure.microsoft.com/en-us/products/devops/pipelines)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-16%20Private-4169E1?style=flat-square&logo=postgresql&logoColor=white)](https://azure.microsoft.com/en-us/products/postgresql)
[![License: MIT](https://img.shields.io/badge/License-MIT-22C55E?style=flat-square)](./LICENSE)

</div>

---

## Table of Contents

- [Architecture Overview](#architecture-overview)
- [Azure DevOps CI/CD Pipelines](#azure-devops-cicd-pipelines)
- [Architectural Pillars & Security Controls](#architectural-pillars--security-controls)
- [Network & Subnet Allocation](#network--subnet-allocation)
- [Application Tiers (Frontend Nginx + Backend App Service)](#application-tiers-frontend-nginx--backend-app-service)
- [Database Initialization & Telemetry Ingestion](#database-initialization--telemetry-ingestion)
- [Modular Repository Structure](#modular-repository-structure)
- [Prerequisites & Key Vault Contract](#prerequisites--key-vault-contract)
- [Provisioning & Deployment Runbook](#provisioning--deployment-runbook)
- [License](#license)
- [Author & Architecture Credit](#author--architecture-credit)

---

## Architecture Overview

This repository provisions a modular, security-hardened **hub-and-spoke Azure landing zone** in **Central India** for the **NextOps Industrial** telemetry and digital-twin platform, paired with **end-to-end Azure DevOps CI/CD pipelines**:

- **Frontend Tier (`vm-nextops-lin02`)**: Ubuntu Linux VM (`Standard_D2s_v5`) in `frontend-subnet` running **Nginx** to serve the React/Vite SPA static build (`nextops-dashboard-build.zip`) and reverse-proxy `/api/` requests to the backend App Service.
- **API Tier (`nextops-be`)**: VNet-integrated Linux App Service (`Python 3.12`) running **FastAPI + Uvicorn** (`port 8000`) with private outbound routing into the spoke VNet.
- **Data Tier (`nextops-dev-psql-db`)**: Private **Azure Database for PostgreSQL Flexible Server (`v16`)** with zero public internet exposure and Azure Private DNS resolution.
- **Management & Ingestion Tier (`vm-nextops-lin01`)**: Dedicated Ubuntu jumpbox VM (`Standard_D2s_v5`) in `vm-subnet` used for secure VNet-internal database administration and scheduled telemetry ingestion.

![NextOps Deployment Plan](./docs/nextops-deployment-plan.jpg)

### Traffic & Control Flow

```mermaid
flowchart LR
  User["User / Browser"] -->|"HTTP :80"| VM2["Frontend VM: vm-nextops-lin02<br/>Nginx (10.126.1.0/24)"]
  VM2 -->|"HTTPS /api/ Reverse Proxy"| BE["App Service: nextops-be<br/>Python 3.12 FastAPI (B1)"]
  BE -->|"VNet Integration<br/>(vnet_route_all_enabled)"| S_BE["Backend Subnet<br/>10.126.2.0/24 (Delegated)"]
  S_BE -->|"Private DNS + TCP 5432<br/>(sslmode=require)"| DB["PostgreSQL Flexible Server v16<br/>10.126.3.0/24 (Delegated)"]
  Admin["Operator / ADO Pipeline<br/>(SSH :22)"] -->|Public IP| VM1["Jumpbox VM: vm-nextops-lin01<br/>10.126.4.0/24"]
  VM1 -->|"psql (SSL required)"| DB
  HUB["Hub VNet<br/>10.125.0.0/16"] <-->|"Bidirectional VNet Peering"| SPK["Spoke VNet<br/>10.126.0.0/16"]
  KV["Azure Key Vault: onepskv<br/>(rg-oneps-keyvault)"] -.->|"Secrets"| TF["Terraform & ADO Pipelines"]
```

---

## Azure DevOps CI/CD Pipelines

All four pipelines run on the **self-hosted Mac Mini agent pool (`Default`)**, authenticate via Azure Service Connection **`NovemberSP`**, and retrieve secrets dynamically from **`onepskv`**.

### Pipeline Orchestration

```mermaid
flowchart TD
  INFRA["1. nextops-infra-pipeline.yml<br/>(Manual Trigger: dev | prod)"]
  PLAN["Stage 1: Terraform Init & Plan"]
  APPROVE["Stage 2: ManualValidation@1<br/>(Approval Gate)"]
  APPLY["Stage 3: Terraform Apply +<br/>Publish 'terraform-outputs' Artifact"]

  INGEST["2. nextops-data-ingestion-pipeline.yml<br/>(Pipeline Trigger + 5-min Cron */5 * * * *)"]
  BE_PIPE["3. nextops-backend-pipeline.yml<br/>(Pipeline Trigger on main)"]
  FE_PIPE["4. nextops-dashboard-pipeline.yml<br/>(Pipeline Trigger on main)"]

  INFRA --> PLAN --> APPROVE --> APPLY
  APPLY -->|"deployment-details.json"| INGEST
  APPLY -->|"deployment-details.json"| BE_PIPE
  APPLY -->|"deployment-details.json"| FE_PIPE
```

### Pipeline Reference

| Pipeline File | Trigger | Target | Key Responsibilities |
| :--- | :--- | :--- | :--- |
| [`nextops-infra-pipeline.yml`](./nextops-infra-pipeline.yml) | Manual (`environment`: `dev` \| `prod`) | Azure Subscription (`NovemberSP`) | Runs `TerraformTask@5` (`init` with remote `azurerm` state in `rgforstate`/`astorageforstate`/`acontainerforstate` + `plan`), pauses at `ManualValidation@1`, runs `apply -auto-approve`, and publishes `deployment-details.json` (`vm1_public_ip`, `vm2_public_ip`, `psql_endpoint`, `backend_webapp_url`) as the `terraform-outputs` artifact. |
| [`nextops-data-ingestion-pipeline.yml`](./nextops-data-ingestion-pipeline.yml) | `infra-nextops` completion + **Cron `*/5 * * * *`** | `vm-nextops-lin01` → PostgreSQL | Downloads `terraform-outputs`, fetches `vm-username`, `vm-password`, `db-username`, `db-password` from `onepskv`, installs `jq`/`sshpass` on the Mac agent if needed, SCPs `nextops-db-init.sh` + `0600` env file to `vm-nextops-lin01`, installs `postgresql-client` if missing, and inserts **100 new telemetry records** per run. |
| [`nextops-backend-pipeline.yml`](./nextops-backend-pipeline.yml) | `infra-nextops` completion (`main`) | App Service (`nextops-be`) | Validates `nextops-backend.zip`, resolves Resource Group dynamically, URL-encodes `DATABASE_URL` (`?sslmode=require`), sets `app_settings` (`SCM_DO_BUILD_DURING_DEPLOYMENT=true`, `ENABLE_ORYX_BUILD=true`, `WEBSITES_PORT=8000`), sets `PYTHON\|3.12` + `uvicorn` startup command, deploys via `AzureWebApp@1` (`zipDeploy`), restarts, and polls `/health` (18 × 10s). |
| [`nextops-dashboard-pipeline.yml`](./nextops-dashboard-pipeline.yml) | `infra-nextops` completion (`main`) | `vm-nextops-lin02` (Nginx) | Validates `nextops-dashboard-build.zip` (`index.html` + `assets/`), generates Nginx site config (`/api/` proxy to `https://nextops-be.azurewebsites.net/`, SPA fallback, 7-day asset caching), SCPs artifacts to `vm-nextops-lin02`, installs `nginx`/`unzip`, deploys to `/var/www/html`, validates `nginx -t`, restarts Nginx, and polls HTTP `:80` (18 × 10s). |

---

## Architectural Pillars & Security Controls

| Pillar | Implementation |
| :--- | :--- |
| **Hub-and-Spoke Segmentation** | Separates shared connectivity (`vnet-nextops-<env>-hub01`) from workload tiers (`vnet-nextops-<env>-spk01`) using bidirectional VNet peering with `allow_forwarded_traffic = true`. |
| **Zero Public Exposure on Data Tier** | PostgreSQL Flexible Server runs with `public_network_access_enabled = false`, delegated to `subnet-nextops-<env>-pg01`, and resolved internally via `nextops-psqlflexibleserver.postgres.database.azure.com`. |
| **VNet-Integrated Compute** | The FastAPI backend App Service integrates with `subnet-nextops-<env>-be01` (`Microsoft.Web/serverFarms` delegation) and enforces `vnet_route_all_enabled = true` so all DB traffic stays on private IP space. |
| **Remote State & Zero-Secret Repo** | `environments/dev/backend.tf` uses `backend "azurerm" {}` configured at pipeline runtime (`<env>.nextops.terraform.tfstate`). Secrets are fetched dynamically from Azure Key Vault (`onepskv`), and `.gitignore` excludes all `*.tfstate` and `.terraform/` artifacts. |
| **Gated Infrastructure Delivery** | Every infrastructure change passes through `Terraform Plan` → `ManualValidation@1` approval → `Terraform Apply` before downstream app and data pipelines execute. |

---

## Network & Subnet Allocation

| VNet / Subnet | Naming (`<env>` = `dev` \| `prod`) | CIDR | Delegation / Role |
| :--- | :--- | :--- | :--- |
| **Hub VNet** | `vnet-nextops-<env>-hub01` | `10.125.0.0/16` | Connectivity hub, peered with spoke |
| **Spoke VNet** | `vnet-nextops-<env>-spk01` | `10.126.0.0/16` | Workload spoke, linked to Private DNS Zone |
| **Frontend Subnet** | `subnet-nextops-<env>-fe01` | `10.126.1.0/24` | Frontend Nginx VM (`vm-nextops-lin02` in `dev`), NSG SSH `:22` + HTTP `:80` |
| **Backend Subnet** | `subnet-nextops-<env>-be01` | `10.126.2.0/24` | Delegated: `Microsoft.Web/serverFarms` (App Service VNet integration) |
| **Database Subnet** | `subnet-nextops-<env>-pg01` | `10.126.3.0/24` | Delegated: `Microsoft.DBforPostgreSQL/flexibleServers` |
| **Jumpbox Subnet** | `subnet-nextops-<env>-vm01` | `10.126.4.0/24` | Management & ingestion VM (`vm-nextops-lin01`), NSG SSH `:22` |

---

## Application Tiers (Frontend Nginx + Backend App Service)

### Backend App Service (`nextops-be`)

Provisioned via [`modules/webapp`](./modules/webapp/README.md) on **Azure App Service for Linux** (`https_only = true`, `always_on = true`, VNet-integrated into `backend-subnet`):

| Setting | Value |
| :--- | :--- |
| **App Service / Plan** | `nextops-be` / `asp-linux-webapp-backend` (`Linux`, `B1`) |
| **Runtime** | `PYTHON\|3.12` |
| **Startup Command** | `python -m uvicorn main:app --host 0.0.0.0 --port 8000` |
| **`WEBSITES_PORT` / `PORT`** | `8000` |
| **`SCM_DO_BUILD_DURING_DEPLOYMENT`** | `true` (`ENABLE_ORYX_BUILD=true` in pipeline) |
| **`DATABASE_URL`** | `postgresql://<url_encoded_user>:<url_encoded_pass>@<psql_fqdn>:5432/nextops?sslmode=require` |
| **Health Endpoint** | `https://nextops-be.azurewebsites.net/health` |

### Frontend Nginx (`vm-nextops-lin02`)

Deployed by [`nextops-dashboard-pipeline.yml`](./nextops-dashboard-pipeline.yml) onto `vm-nextops-lin02`:

- Serves the prebuilt React/Vite SPA (`nextops-dashboard-build.zip`) from `/var/www/html` with `try_files $uri $uri/ /index.html`.
- Proxies `/api/` to `https://nextops-be.azurewebsites.net/` (`proxy_ssl_server_name on`, `Host nextops-be.azurewebsites.net`).
- Caches static assets (`.js`, `.css`, images, fonts) for 7 days (`Cache-Control "public, max-age=604800"`).

> Note: `environments/prod` also retains the App Service `frontend-webapp` option (`Node 24-LTS` + `pm2`) in [`modules/webapp`](./modules/webapp/README.md) for full PaaS deployments.

---

## Database Initialization & Telemetry Ingestion

[`nextops-db-init.sh`](./nextops-db-init.sh) supports both **interactive execution** and **automated Azure DevOps pipeline execution** (`DB_USER`, `DB_PASSWORD`, `DB_NAME`, `DB_HOST`, `DB_PORT`):

1. Ensures target database (`nextops`) exists.
2. Creates `public.telemetry` and index `idx_telemetry_device_timestamp` if missing.
3. Appends **100 new randomized telemetry records** per run across `DEV-001`–`DEV-050` (`Pump`, `Compressor`, `Valve` across `North`, `South`, `West` regions with `component_metrics` JSONB) while preserving all existing records.

---

## Modular Repository Structure

| Component | Path | Documentation |
| :--- | :--- | :--- |
| **Infrastructure Pipeline** | `nextops-infra-pipeline.yml` | [Azure DevOps CI/CD Pipelines](#azure-devops-cicd-pipelines) |
| **Data Ingestion Pipeline** | `nextops-data-ingestion-pipeline.yml` | [Azure DevOps CI/CD Pipelines](#azure-devops-cicd-pipelines) |
| **Backend Deployment Pipeline** | `nextops-backend-pipeline.yml` | [Azure DevOps CI/CD Pipelines](#azure-devops-cicd-pipelines) |
| **Frontend Deployment Pipeline** | `nextops-dashboard-pipeline.yml` | [Azure DevOps CI/CD Pipelines](#azure-devops-cicd-pipelines) |
| **Dev Environment** | `environments/dev/` | [environments/dev/README.md](./environments/dev/README.md) |
| **Prod Environment** | `environments/prod/` | [environments/prod/README.md](./environments/prod/README.md) |
| **Resource Group Module** | `modules/resource group/` | [modules/resource group/README.md](./modules/resource%20group/README.md) |
| **Hub & Spoke Network Module** | `modules/hub and spoke network/` | [modules/hub and spoke network/README.md](./modules/hub%20and%20spoke%20network/README.md) |
| **Virtual Machine Module** | `modules/virtual machine/` | [modules/virtual machine/README.md](./modules/virtual%20machine/README.md) |
| **Private DNS Zone Module** | `modules/private dns zone /` | [modules/private dns zone /README.md](./modules/private%20dns%20zone%20/README.md) |
| **PostgreSQL Flexible Server Module** | `modules/database for postgreSQL /` | [modules/database for postgreSQL /README.md](./modules/database%20for%20postgreSQL%20/README.md) |
| **Web App Module** | `modules/webapp/` | [modules/webapp/README.md](./modules/webapp/README.md) |

---

## Prerequisites & Key Vault Contract

1. **Azure DevOps**:
   - Self-hosted agent pool `Default` (Mac Mini with Homebrew, `jq`, `sshpass`, `az`, `terraform`).
   - Service Connection `NovemberSP` with permissions on the target subscription, `onepskv` Key Vault, and `rgforstate` Terraform state storage.
2. **External Azure Key Vault (`onepskv` in `rg-oneps-keyvault`)**:
   - `vm-username` & `vm-password` (or `linux-vm-ssh-public-key`)
   - `db-username` & `db-password`

---

## Provisioning & Deployment Runbook

### Automated (Recommended — Azure DevOps)

1. Run **`nextops-infra-pipeline.yml`** in Azure DevOps and select `dev` or `prod`.
2. Review the `Terraform Plan` output and approve **`ManualValidation@1`**.
3. Upon `Terraform Apply` completion, `terraform-outputs` automatically triggers:
   - **`nextops-data-ingestion-pipeline.yml`** (seeds 100 rows and continues every 5 minutes)
   - **`nextops-backend-pipeline.yml`** (configures & deploys `nextops-be` + verifies `/health`)
   - **`nextops-dashboard-pipeline.yml`** (configures Nginx on `vm-nextops-lin02` + verifies HTTP `:80`)

### Manual CLI Fallback

```bash
# 1. Provision infra (pass -backend-config if using remote state)
cd environments/dev
terraform init
terraform plan
terraform apply

# 2. Initialize & seed DB from jumpbox VM
scp nextops-db-init.sh <vm_username>@<vm1_public_ip>:~
ssh <vm_username>@<vm1_public_ip> "chmod +x nextops-db-init.sh && ./nextops-db-init.sh"

# 3. Deploy backend ZIP
./nextops-deploy-backend.sh
```

---

## License

This project is licensed under the **MIT License** — see the [LICENSE](./LICENSE) file for details.

---

## Author & Architecture Credit

- **Infrastructure Design, Landing Zone Architecture & CI/CD Pipelines**: **Sanjeev Singh** ([GitHub](https://github.com/sanjiivsingh))
- **Scope**: End-to-end Azure landing zone architecture, hub-and-spoke network topology, reusable Terraform child modules, private PostgreSQL + Private DNS integration, App Service & Nginx reverse-proxy configuration, and 4-pipeline Azure DevOps CI/CD automation.
