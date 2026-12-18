#!/usr/bin/env bash

set -euo pipefail

echo "======================================"
echo " Day 3 - Azure Bicep Rebuild"
echo "======================================"

# Check prerequisites
command -v az >/dev/null || {
  echo "ERROR: Azure CLI is not installed."
  exit 1
}

if [[ ! -f infra/storage-baseline.bicep ]]; then
  echo "ERROR: infra/storage-baseline.bicep not found."
  echo "Run this script from devops-day1-lab."
  exit 1
fi

# Check Azure authentication
echo
echo "Checking Azure login..."

if ! az account show >/dev/null 2>&1; then
  echo "Please sign in using your XtremeLabs credentials."
  az login
fi

# Select the subscription explicitly
echo
echo "Available Azure subscriptions:"
az account list --query "[].{Name:name,ID:id,Status:state}" -o table

echo
read -r -p "Enter your approved subscription ID: " SUBSCRIPTION

if [[ -z "$SUBSCRIPTION" ]]; then
  echo "ERROR: Subscription ID cannot be empty."
  exit 1
fi

az account set --subscription "$SUBSCRIPTION"

echo
echo "Selected subscription:"
az account show \
  --query "{Name:name,ID:id,Status:state}" \
  --output table

read -r -p "Confirm this is your approved XtremeLabs subscription (yes/no): " CONFIRM

if [[ "$CONFIRM" != "yes" ]]; then
  echo "Stopped. Incorrect subscription."
  exit 1
fi

# Collect configuration for this session
echo
echo "======================================"
echo " Session Configuration"
echo "======================================"

read -r -p "Resource group [rg-day3-training-craig]: " RG
RG="${RG:-rg-day3-training-craig}"

read -r -p "Azure region [centralindia]: " LOCATION
LOCATION="${LOCATION:-centralindia}"

read -r -p "Storage account name [day3storagecraig161]: " STORAGE
STORAGE="${STORAGE:-day3storagecraig161}"

# Basic input validation
if [[ ! "$RG" =~ ^[a-zA-Z0-9_.()-]+$ ]]; then
  echo "ERROR: Invalid resource group name."
  exit 1
fi

if [[ ! "$LOCATION" =~ ^[a-z0-9]+$ ]]; then
  echo "ERROR: Invalid Azure region format."
  exit 1
fi

if [[ ! "$STORAGE" =~ ^[a-z0-9]{3,24}$ ]]; then
  echo "ERROR: Storage name must be 3-24 lowercase letters or numbers."
  exit 1
fi

echo
echo "Proposed Azure configuration:"
echo "Subscription:   $SUBSCRIPTION"
echo "Resource group: $RG"
echo "Region:         $LOCATION"
echo "Storage:        $STORAGE"

read -r -p "Are all these values approved? (yes/no): " CONFIRM

if [[ "$CONFIRM" != "yes" ]]; then
  echo "Stopped. Configuration not approved."
  exit 1
fi

# Check whether the resource group already exists
echo
echo "Checking resource group..."

RG_EXISTS=$(az group exists --name "$RG" --output tsv)

if [[ "$RG_EXISTS" == "true" ]]; then
  echo "ERROR: Resource group already exists."
  echo "Stopping to avoid modifying existing infrastructure."
  exit 1
fi

# Check storage account name availability
echo
echo "Checking storage account name..."

AVAILABLE=$(az storage account check-name \
  --name "$STORAGE" \
  --query nameAvailable \
  --output tsv)

if [[ "$AVAILABLE" != "true" ]]; then
  echo "ERROR: Storage account name is unavailable."
  echo "Choose another globally unique name."
  exit 1
fi

echo "Storage account name is available."

# Validate Bicep
echo
echo "Validating Bicep template..."

az bicep build \
  --file infra/storage-baseline.bicep \
  --stdout >/dev/null

echo "Bicep validation successful."

# Request resource group creation authorisation
echo
read -r -p "Has resource group creation been authorised? (yes/no): " CONFIRM

if [[ "$CONFIRM" != "yes" ]]; then
  echo "Stopped before resource creation."
  exit 1
fi

echo
echo "Creating resource group..."

az group create \
  --name "$RG" \
  --location "$LOCATION" \
  --output table

# Preview the storage deployment
echo
echo "======================================"
echo " Azure What-If Preview"
echo "======================================"

az deployment group what-if \
  --resource-group "$RG" \
  --template-file infra/storage-baseline.bicep \
  --parameters storageAccountName="$STORAGE"

echo
echo "Review the predicted changes carefully."
echo "Do not proceed without the required deployment approval."

read -r -p "After approval, type DEPLOY to continue: " CONFIRM

if [[ "$CONFIRM" != "DEPLOY" ]]; then
  echo "Storage deployment cancelled."
  exit 0
fi

# Deploy the Bicep template
echo
echo "Deploying Azure Storage account..."

az deployment group create \
  --resource-group "$RG" \
  --template-file infra/storage-baseline.bicep \
  --parameters storageAccountName="$STORAGE" \
  --query "{Status:properties.provisioningState}" \
  --output table

# Verify the deployed resource
echo
echo "Verifying Azure Storage account..."

az storage account show \
  --resource-group "$RG" \
  --name "$STORAGE" \
  --query "{id:id,sku:sku.name,https:enableHttpsTrafficOnly,tls:minimumTlsVersion,publicBlob:allowBlobPublicAccess}" \
  --output json

echo
echo "======================================"
echo " Rebuild completed"
echo "======================================"

echo "Resource group: $RG"
echo "Storage account: $STORAGE"
echo
echo "Keep these values for Day 3 Lab 2."
