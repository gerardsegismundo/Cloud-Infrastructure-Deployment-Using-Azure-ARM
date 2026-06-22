# Azure ARM Template Pipeline Project

An enterprise-grade Azure infrastructure deployment project using **Azure Resource Manager (ARM) Templates** deployed through **Azure DevOps Pipelines**. This project follows Infrastructure as Code (IaC) best practices with multi-environment support (Dev, Test, Prod), template validation, What-If analysis, and automated deployment via Azure DevOps.

---

## Table of Contents

1. [Project Overview](#project-overview)
2. [Architecture Diagram](#architecture-diagram)
3. [Azure Repo Setup](#azure-repo-setup)
4. [Azure Service Connection Setup](#azure-service-connection-setup)
5. [Pipeline Setup](#pipeline-setup)
6. [ARM Template Explanation](#arm-template-explanation)
7. [Deployment Steps](#deployment-steps)
8. [Validation Steps](#validation-steps)
9. [What-If Example](#what-if-example)
10. [Cleanup Commands](#cleanup-commands)
11. [Project Structure](#project-structure)

---

## Project Overview

This project provides a complete, reusable CI/CD pipeline for deploying Azure infrastructure using ARM Templates. It is designed to be used in academic or professional settings to demonstrate:

- **Infrastructure as Code (IaC)** using ARM Templates
- **Multi-environment deployment** with parameterization (Dev → Test → Prod)
- **Azure DevOps Pipelines** with YAML-based definitions
- **Pipeline validation** stages (Validation, What-If, Deployment)
- **Azure CLI** integration with `AzureCLI@2` task
- **Azure Service Connection** for secure Azure authentication

### What Gets Deployed

| Resource | Type | SKU / Tier |
|----------|------|------------|
| Resource Group | `Microsoft.Resources/resourceGroups` | N/A |
| Storage Account | `Microsoft.Storage/storageAccounts` | Standard_LRS, StorageV2 |

### Environment Configuration

| Environment | Location | Resource Group Name | Storage Account Name |
|-------------|----------|-------------------|---------------------|
| **Dev** | eastus | rg-azurepipeline-dev | stazurepipelinedev |
| **Test** | eastus2 | rg-azurepipeline-test | stazurepipelinetest |
| **Prod** | westus | rg-azurepipeline-prod | stazurepipelineprod |

---

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                      Azure DevOps Organization                   │
│                                                                  │
│  ┌──────────────┐    ┌──────────────┐    ┌────────────────────┐ │
│  │  Azure Repo   │    │  Azure       │    │  Azure DevOps      │ │
│  │  (Source)     │───▶│  Pipeline    │───▶│  Service Connection │ │
│  └──────────────┘    └──────┬───────┘    └─────────┬──────────┘ │
│                             │                       │            │
└─────────────────────────────┼───────────────────────┼────────────┘
                              │                       │
                              ▼                       ▼
                    ┌─────────────────────────────────────┐
                    │          Azure Subscription          │
                    │                                      │
                    │  ┌─────────────────────────────────┐ │
                    │  │  Stage 1: Validate ARM Templates │ │
                    │  │  az deployment group validate    │ │
                    │  └──────────────┬──────────────────┘ │
                    │                 │                     │
                    │  ┌──────────────▼──────────────────┐ │
                    │  │  Stage 2: What-If Deployment    │ │
                    │  │  az deployment group what-if    │ │
                    │  └──────────────┬──────────────────┘ │
                    │                 │                     │
                    │  ┌──────────────▼──────────────────┐ │
                    │  │  Stage 3: Deploy ARM Templates   │ │
                    │  │  az deployment group create      │ │
                    │  └──────────────┬──────────────────┘ │
                    │                 │                     │
                    │                 ▼                     │
                    │  ┌──────────────────────────────┐    │
                    │  │  rg-azurepipeline-{env}      │    │
                    │  │  ├── Resource Group          │    │
                    │  │  └── Storage Account         │    │
                    │  │      (Standard_LRS, V2)      │    │
                    │  └──────────────────────────────┘    │
                    └──────────────────────────────────────┘


Pipeline Stages Flow:

    ┌──────────┐     ┌──────────┐     ┌──────────┐
    │ Validate │────▶│ What-If  │────▶│  Deploy  │
    │  Stage 1 │     │  Stage 2 │     │  Stage 3 │
    └──────────┘     └──────────┘     └──────────┘
         │                │                │
         ▼                ▼                ▼
    Template         Preview of       Actual Azure
    Syntax &         changes to       Resource
    Validation       be applied       Deployment
```

---

## Azure Repo Setup

### Step 1: Create a New Repository in Azure DevOps

1. Navigate to **Azure DevOps** → **Your Project** → **Repos**
2. Click **Initialize** or **Import Repository**
3. Choose **Git** as the repository type
4. Name the repository (e.g., `azure-arm-pipeline`)
5. Click **Create**

### Step 2: Clone the Repository Locally

```bash
# Clone the repository
git clone https://dev.azure.com/{organization}/{project}/_git/azure-arm-pipeline

# Navigate into the project directory
cd azure-arm-pipeline
```

### Step 3: Add Project Files

```bash
# Copy all project files into the cloned repository
# Then commit and push
git add .
git commit -m "Initial commit: Azure ARM Template Pipeline project"
git push origin main
```

---

## Azure Service Connection Setup

### Step 1: Create a Service Principal (Azure AD Application)

```bash
# Login to Azure
az login

# Create a Service Principal with Contributor role
az ad sp create-for-rbac \
  --name "sp-azure-pipeline" \
  --role Contributor \
  --scopes /subscriptions/{subscription-id} \
  --sdk-auth

# Note: The JSON output contains the credentials needed for the Service Connection
```

### Step 2: Create the Service Connection in Azure DevOps

1. Navigate to **Azure DevOps** → **Project Settings** (bottom left)
2. Go to **Service Connections** → **Create Service Connection**
3. Select **Azure Resource Manager**
4. Choose **Service Principal (Manual)** or **Service Principal (Automatic)**:

   **Option A: Automatic (Recommended)**
   - Select the Azure subscription
   - Click **Authorize**
   - Fill in the Azure subscription details
   - Name the connection (e.g., `AzureServiceConnection`)
   - Click **OK**

   **Option B: Manual (using Service Principal JSON)**
   - **Authentication Method:** Service Principal
   - **Environment:** Azure Cloud
   - **Scope Level:** Subscription
   - **Subscription ID:** Your Azure subscription ID
   - **Subscription Name:** Your Azure subscription display name
   - **Service Principal ID:** The `clientId` from the JSON output
   - **Service Principal Key:** The `clientSecret` from the JSON output
   - **Tenant ID:** The `tenantId` from the JSON output
   - **Service Connection Name:** `AzureServiceConnection`
   - Click **Verify** to test the connection
   - Click **OK**

### Step 3: Update Pipeline Variables

In `.azure-pipelines/arm-pipeline.yml`, update the `serviceConnection` variable:

```yaml
variables:
  - name: serviceConnection
    value: 'AzureServiceConnection'  # Replace with your connection name
```

---

## Pipeline Setup

### Step 1: Create the Pipeline

1. Navigate to **Azure DevOps** → **Pipelines** → **Create Pipeline**
2. Select **Azure Repos Git**
3. Select your repository
4. Select **Existing Azure Pipelines YAML file**
5. Path: `/.azure-pipelines/arm-pipeline.yml`
6. Click **Continue**

### Step 2: Configure Pipeline Variables

In the pipeline editor, go to **Variables** and add:

| Variable | Value | Example |
|----------|-------|---------|
| `serviceConnection` | Your Azure Service Connection name | `AzureServiceConnection` |
| `environment` | Target environment | `dev` |
| `location` | Azure region | `eastus` |
| `resourceGroupName` | Resource Group name | `rg-azurepipeline-dev` |
| `storageAccountName` | Storage Account name | `stazurepipelinedev` |

Alternatively, set these in **Library** → **Variable Groups** for reuse across pipelines.

### Step 3: Run the Pipeline

1. Click **Run** to execute the pipeline
2. The pipeline will execute 3 sequential stages:
   - **Validate** - Validates ARM Templates
   - **WhatIf** - Shows What-If deployment preview
   - **Deploy** - Deploys the ARM Templates to Azure

---

## ARM Template Explanation

### Resource Group Template (`arm-templates/resource-group/azuredeploy.json`)

This template creates an Azure Resource Group using subscription-level deployment.

**Key Components:**

- **$schema**: `2019-04-01/deploymentTemplate.json` - Subscription-level deployment schema
- **Parameters**:
  - `resourceGroupName` (string) - The name of the Resource Group
  - `location` (string) - The Azure region
  - `tags` (object, optional) - Tags for the Resource Group
- **Resources**:
  - `Microsoft.Resources/resourceGroups` - Creates the Resource Group
- **Outputs**: Returns the Resource Group name and location

**Deployment Type**: Subscription-level (`az deployment sub create`), because a Resource Group must be created before resources can be deployed into it.

### Storage Account Template (`arm-templates/storage-account/azuredeploy.json`)

This template creates an Azure Storage Account within an existing Resource Group.

**Key Components:**

- **$schema**: `2019-04-01/deploymentTemplate.json` - Resource Group-level deployment schema
- **Parameters**:
  - `storageAccountName` (string) - Globally unique name (3-24 lowercase chars)
  - `location` (string) - Azure region
  - `skuName` (string, default: `Standard_LRS`) - Performance tier
  - `kind` (string, default: `StorageV2`) - Storage account type
  - `accessTier` (string, default: `Hot`) - Access tier
  - `minimumTlsVersion` (string, default: `TLS1_2`) - Minimum TLS version
  - `supportsHttpsTrafficOnly` (bool, default: `true`) - HTTPS enforcement
  - `tags` (object, optional) - Tags for the Storage Account
- **Resources**:
  - `Microsoft.Storage/storageAccounts` - Creates the Storage Account
- **Outputs**: Returns the Storage Account name, endpoints (blob, table, queue, file), and location

**Deployment Type**: Resource Group-level (`az deployment group create`), because it deploys into an existing Resource Group.

### Parameter Strategy

Two layers of parameterization:

1. **ARM Template Parameters** (`arm-templates/**/azuredeploy.parameters.json`):
   - Use `#{variableName}#` tokens as placeholders
   - These are replaced at deployment time with actual values

2. **Environment Parameters** (`environments/{env}/parameters.json`):
   - Contains environment-specific values
   - Used to populate the ARM template parameters

3. **Pipeline Variables** (Azure DevOps):
   - Define values for `#{}` tokens
   - Can be overridden per pipeline run

---

## Deployment Steps

### Prerequisites

- **Azure CLI** installed ([Install Guide](https://docs.microsoft.com/en-us/cli/azure/install-azure-cli))
- **Azure DevOps** organization and project
- **Azure Subscription** with Contributor permissions
- **Git** installed

### Option 1: Azure DevOps Pipeline (Recommended)

1. Push the code to your Azure Repo
2. Create the pipeline pointing to `.azure-pipelines/arm-pipeline.yml`
3. Configure pipeline variables
4. Run the pipeline

### Option 2: Local Shell Scripts

```bash
# Navigate to the scripts directory
cd scripts/

# Make scripts executable (if not already)
chmod +x deploy-dev.sh deploy-test.sh deploy-prod.sh

# Deploy to Dev
./deploy-dev.sh

# Deploy to Test
./deploy-test.sh

# Deploy to Prod
./deploy-prod.sh
```

### Option 3: Azure CLI Manual Deployment

```bash
# Login to Azure
az login

# Set your subscription
az account set --subscription "YOUR-SUBSCRIPTION-ID"

# -----------------------------------------------------------
# Deploy Resource Group (Subscription-level)
# -----------------------------------------------------------
az deployment sub create \
  --location eastus \
  --template-file arm-templates/resource-group/azuredeploy.json \
  --parameters @arm-templates/resource-group/azuredeploy.parameters.json \
    resourceGroupName=rg-azurepipeline-dev \
    location=eastus \
    environment=dev \
  --output table

# -----------------------------------------------------------
# Deploy Storage Account (Resource Group-level)
# -----------------------------------------------------------
az deployment group create \
  --resource-group rg-azurepipeline-dev \
  --template-file arm-templates/storage-account/azuredeploy.json \
  --parameters @arm-templates/storage-account/azuredeploy.parameters.json \
    storageAccountName=stazurepipelinedev \
    location=eastus \
    environment=dev \
  --output table
```

---

## Validation Steps

The pipeline automatically validates templates in **Stage 1**. You can also validate manually:

### Validate Resource Group Template

```bash
az deployment group validate \
  --resource-group rg-azurepipeline-dev \
  --template-file arm-templates/resource-group/azuredeploy.json \
  --parameters @arm-templates/resource-group/azuredeploy.parameters.json \
    resourceGroupName=rg-azurepipeline-dev \
    location=eastus \
    environment=dev \
  --output table
```

### Validate Storage Account Template

```bash
az deployment group validate \
  --resource-group rg-azurepipeline-dev \
  --template-file arm-templates/storage-account/azuredeploy.json \
  --parameters @arm-templates/storage-account/azuredeploy.parameters.json \
    storageAccountName=stazurepipelinedev \
    location=eastus \
    environment=dev \
  --output table
```

### Expected Validation Output

```
=== Resource Group Template ===
Name               ResourceGroup     State
-----------------  ----------------  ---------
resourceGroupName  rg-azurepipeline-dev  Succeeded

=== Storage Account Template ===
Name                 ResourceGroup          State
-------------------  ---------------------  ---------
storageAccountName   rg-azurepipeline-dev   Succeeded
```

If validation fails, review the error messages in the output and fix any issues in the template before proceeding.

---

## What-If Example

The What-If operation allows you to preview the changes that will be made before actually deploying. This is executed in **Stage 2** of the pipeline.

### Command Syntax

```bash
az deployment group what-if \
  --resource-group rg-azurepipeline-dev \
  --template-file arm-templates/storage-account/azuredeploy.json \
  --parameters @arm-templates/storage-account/azuredeploy.parameters.json \
    storageAccountName=stazurepipelinedev \
    location=eastus \
    environment=dev \
  --output table
```

### Sample What-If Output

```
Resource and property changes are indicated with this symbol:
  + Create

The deployment will update the following scope:

Scope: /subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-azurepipeline-dev

  + Microsoft.Storage/storageAccounts/stazurepipelinedev

    apiVersion             : 2023-01-01
    id                     : /subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-azurepipeline-dev/providers/Microsoft.Storage/storageAccounts/stazurepipelinedev
    kind                   : StorageV2
    location               : eastus
    name                   : stazurepipelinedev
    properties.accessTier  : Hot
    properties.minimumTlsVersion : TLS1_2
    properties.supportsHttpsTrafficOnly : true
    sku.name               : Standard_LRS
    sku.tier               : Standard
    tags.Environment       : dev
    tags.ManagedBy         : AzureDevOps
    tags.Project           : AzurePipelineProject
    type                   : Microsoft.Storage/storageAccounts

Resource changes: 1 to create.
```

### Interpreting What-If Results

| Symbol | Meaning |
|--------|---------|
| `+` Create | Resource will be created |
| `~` Modify | Resource properties will change |
| `=` No Change | Resource exists and no changes needed |
| `-` Delete | Resource will be deleted (use with caution) |

---

## Cleanup Commands

### Delete Resources via Azure CLI

```bash
# Delete entire Resource Group and all resources inside it
az group delete --name rg-azurepipeline-dev --yes --no-wait

# Delete Test
az group delete --name rg-azurepipeline-test --yes --no-wait

# Delete Prod
az group delete --name rg-azurepipeline-prod --yes --no-wait
```

### Using the Deploy Script Cleanup Function

Each deployment script includes a cleanup function. Run the script and select the cleanup option when prompted:

```bash
cd scripts/
./deploy-dev.sh
# Follow the prompt to clean up
```

### Delete Azure DevOps Resources

1. **Delete Pipeline**: Go to **Pipelines** → Select pipeline → **...** → **Delete**
2. **Delete Service Connection**: Go to **Project Settings** → **Service Connections** → Select connection → **...** → **Delete**
3. **Delete Repository**: Go to **Repos** → **Files** → **...** → **Delete repository**

### Delete Service Principal

```bash
# Find the Service Principal
az ad sp list --display-name "sp-azure-pipeline" --query "[].appId" -o tsv

# Delete the Service Principal (replace APP_ID with actual ID)
az ad sp delete --id "APP_ID"
```

---

## Project Structure

```
azure-arm-pipeline/
│
├── .azure-pipelines/
│   └── arm-pipeline.yml           # Azure DevOps Pipeline definition (3 stages)
│
├── arm-templates/
│   ├── resource-group/
│   │   ├── azuredeploy.json       # Resource Group ARM Template
│   │   └── azuredeploy.parameters.json  # Parameters (uses #{} tokens)
│   │
│   └── storage-account/
│       ├── azuredeploy.json       # Storage Account ARM Template (Standard_LRS, V2)
│       └── azuredeploy.parameters.json  # Parameters (uses #{} tokens)
│
├── environments/
│   ├── dev/
│   │   └── parameters.json        # Dev environment-specific values
│   ├── test/
│   │   └── parameters.json        # Test environment-specific values
│   └── prod/
│       └── parameters.json        # Prod environment-specific values
│
├── scripts/
│   ├── deploy-dev.sh              # Dev deployment script (Azure CLI)
│   ├── deploy-test.sh             # Test deployment script (Azure CLI)
│   └── deploy-prod.sh             # Prod deployment script (Azure CLI)
│
├── README.md                      # This file
└── .gitignore                     # Git ignore rules
```

---

## Key Technologies

| Technology | Purpose |
|-----------|---------|
| **ARM Templates** | Infrastructure as Code for Azure resources |
| **Azure DevOps Pipelines** | CI/CD automation with YAML pipeline definitions |
| **Azure CLI** | Command-line deployment and validation |
| **Azure Service Connection** | Secure authentication between Azure DevOps and Azure |
| **Azure Repos** | Git-based source control |

---

## Security Best Practices

1. **Never commit secrets** - Use Azure DevOps Library Variable Groups or Azure Key Vault
2. **Use Service Principals** - Avoid using personal accounts for automated deployments
3. **Enable HTTPS-only** - Storage Account has `supportsHttpsTrafficOnly: true`
4. **Minimum TLS 1.2** - Enforced via `minimumTlsVersion: TLS1_2`
5. **What-If before deployment** - Always review changes before applying

---

## Troubleshooting

### Common Issues

| Issue | Solution |
|-------|----------|
| `AuthorizationFailed` | Check Service Connection permissions |
| `InvalidTemplateDeployment` | Validate templates locally first |
| `StorageAccountAlreadyTaken` | Storage Account names must be globally unique |
| `ResourceGroupNotFound` | Ensure Resource Group exists or create it first |
| `ServiceConnection not found` | Verify the Service Connection name in pipeline variables |

### Diagnostic Commands

```bash
# Check Azure CLI version
az version

# Check current subscription
az account show --output table

# List all Resource Groups
az group list --output table

# List deployments
az deployment group list --resource-group rg-azurepipeline-dev --output table

# View deployment details
az deployment group show \
  --resource-group rg-azurepipeline-dev \
  --name "deployment-name" \
  --output table
```

---

## License

This project is provided for educational purposes as part of an Azure Cloud Engineering curriculum.

---

*Created for Azure DevOps & ARM Template Deployment Demonstration*