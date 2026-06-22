#!/bin/bash

# ============================================================
# Azure ARM Template Deployment Script - Dev Environment
# ============================================================
# This script deploys the ARM templates to the Dev environment.
# Prerequisites:
#   - Azure CLI installed and logged in (az login)
#   - jq installed for JSON parsing
# ============================================================

set -euo pipefail

# -----------------------------------------------------------
# Configuration - Dev Environment
# -----------------------------------------------------------
ENVIRONMENT="dev"
LOCATION="eastus"
RESOURCE_GROUP_NAME="rg-azurepipeline-${ENVIRONMENT}"
STORAGE_ACCOUNT_NAME="st${ENVIRONMENT}azurepipeline"

RG_TEMPLATE_FILE="../arm-templates/resource-group/azuredeploy.json"
RG_PARAMETERS_FILE="../arm-templates/resource-group/azuredeploy.parameters.json"
ST_TEMPLATE_FILE="../arm-templates/storage-account/azuredeploy.json"
ST_PARAMETERS_FILE="../arm-templates/storage-account/azuredeploy.parameters.json"

# -----------------------------------------------------------
# Colors for output
# -----------------------------------------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# -----------------------------------------------------------
# Functions
# -----------------------------------------------------------
print_header() {
    echo -e "\n${CYAN}============================================================${NC}"
    echo -e "${CYAN}  $1${NC}"
    echo -e "${CYAN}============================================================${NC}\n"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

check_prerequisites() {
    print_header "Checking Prerequisites"

    # Check Azure CLI
    if ! command -v az &> /dev/null; then
        print_error "Azure CLI (az) is not installed."
        echo "Install it from: https://docs.microsoft.com/en-us/cli/azure/install-azure-cli"
        exit 1
    fi
    print_success "Azure CLI is installed: $(az version --query '\"azure-cli\"' -o tsv)"

    # Check if logged in
    if ! az account show &> /dev/null; then
        print_warning "Not logged into Azure. Running 'az login'..."
        az login
    fi
    print_success "Azure CLI is logged in."

    # Show current subscription
    SUB_NAME=$(az account show --query "name" -o tsv)
    SUB_ID=$(az account show --query "id" -o tsv)
    print_success "Active Subscription: ${SUB_NAME} (${SUB_ID})"
}

validate_templates() {
    print_header "Stage 1: Validate ARM Templates"

    echo "Validating Resource Group ARM Template..."
    az deployment group validate \
        --resource-group "${RESOURCE_GROUP_NAME}" \
        --template-file "${RG_TEMPLATE_FILE}" \
        --parameters @"${RG_PARAMETERS_FILE}" \
            resourceGroupName="${RESOURCE_GROUP_NAME}" \
            location="${LOCATION}" \
            environment="${ENVIRONMENT}" \
        --output table
    print_success "Resource Group ARM Template validated successfully."

    echo ""
    echo "Validating Storage Account ARM Template..."
    az deployment group validate \
        --resource-group "${RESOURCE_GROUP_NAME}" \
        --template-file "${ST_TEMPLATE_FILE}" \
        --parameters @"${ST_PARAMETERS_FILE}" \
            storageAccountName="${STORAGE_ACCOUNT_NAME}" \
            location="${LOCATION}" \
            environment="${ENVIRONMENT}" \
        --output table
    print_success "Storage Account ARM Template validated successfully."
}

run_what_if() {
    print_header "Stage 2: What-If Deployment Preview"

    echo "Running What-If analysis for Resource Group..."
    az deployment group what-if \
        --resource-group "${RESOURCE_GROUP_NAME}" \
        --template-file "${RG_TEMPLATE_FILE}" \
        --parameters @"${RG_PARAMETERS_FILE}" \
            resourceGroupName="${RESOURCE_GROUP_NAME}" \
            location="${LOCATION}" \
            environment="${ENVIRONMENT}" \
        --output table
    print_success "What-If analysis for Resource Group completed."

    echo ""
    echo "Running What-If analysis for Storage Account..."
    az deployment group what-if \
        --resource-group "${RESOURCE_GROUP_NAME}" \
        --template-file "${ST_TEMPLATE_FILE}" \
        --parameters @"${ST_PARAMETERS_FILE}" \
            storageAccountName="${STORAGE_ACCOUNT_NAME}" \
            location="${LOCATION}" \
            environment="${ENVIRONMENT}" \
        --output table
    print_success "What-If analysis for Storage Account completed."
}

deploy_templates() {
    print_header "Stage 3: Deploy ARM Templates"

    echo "Deploying Resource Group: ${RESOURCE_GROUP_NAME}..."
    az deployment sub create \
        --location "${LOCATION}" \
        --template-file "${RG_TEMPLATE_FILE}" \
        --parameters @"${RG_PARAMETERS_FILE}" \
            resourceGroupName="${RESOURCE_GROUP_NAME}" \
            location="${LOCATION}" \
            environment="${ENVIRONMENT}" \
        --output table
    print_success "Resource Group deployed successfully."

    echo ""
    echo "Deploying Storage Account: ${STORAGE_ACCOUNT_NAME}..."
    az deployment group create \
        --resource-group "${RESOURCE_GROUP_NAME}" \
        --template-file "${ST_TEMPLATE_FILE}" \
        --parameters @"${ST_PARAMETERS_FILE}" \
            storageAccountName="${STORAGE_ACCOUNT_NAME}" \
            location="${LOCATION}" \
            environment="${ENVIRONMENT}" \
        --output table
    print_success "Storage Account deployed successfully."
}

verify_deployment() {
    print_header "Verify Deployment"

    echo "=== Resource Group ==="
    az group show --name "${RESOURCE_GROUP_NAME}" --output table
    echo ""

    echo "=== Storage Account ==="
    az storage account show \
        --name "${STORAGE_ACCOUNT_NAME}" \
        --resource-group "${RESOURCE_GROUP_NAME}" \
        --output table
    echo ""

    print_success "Deployment completed successfully for environment: ${ENVIRONMENT}"
}

cleanup() {
    print_header "Cleanup Resources"

    echo "Are you sure you want to delete the Resource Group '${RESOURCE_GROUP_NAME}' and all its resources? (y/N)"
    read -r CONFIRM
    if [[ "${CONFIRM}" =~ ^[Yy]$ ]]; then
        echo "Deleting Resource Group: ${RESOURCE_GROUP_NAME}..."
        az group delete --name "${RESOURCE_GROUP_NAME}" --yes --no-wait
        print_success "Resource Group deletion initiated."
    else
        print_warning "Cleanup cancelled."
    fi
}

# -----------------------------------------------------------
# Main Execution
# -----------------------------------------------------------
main() {
    echo ""
    echo -e "${CYAN}============================================================${NC}"
    echo -e "${CYAN}  Azure DevSecOps ARM Template Deployment - Dev${NC}"
    echo -e "${CYAN}============================================================${NC}"

    # Change to script directory
    cd "$(dirname "$0")" || exit 1

    check_prerequisites
    validate_templates
    run_what_if

    echo ""
    echo -e "${YELLOW}Proceed with deployment? (y/N)${NC}"
    read -r CONFIRM
    if [[ "${CONFIRM}" =~ ^[Yy]$ ]]; then
        deploy_templates
        verify_deployment
    else
        print_warning "Deployment cancelled by user."
        exit 0
    fi
}

main "$@"