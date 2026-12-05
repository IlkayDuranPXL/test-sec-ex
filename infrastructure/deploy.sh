#!/usr/bin/env bash
# Deployt de volledige HealthBridge Azure-infrastructuur via Bicep.
# Vereisten: Azure CLI aangemeld (az login), bicep CLI beschikbaar.
#
# Gebruik:
#   export SQL_ADMIN_PASSWORD="<sterk-wachtwoord>"
#   bash infrastructure/deploy.sh

set -euo pipefail

RESOURCE_GROUP="healthbridge-lab-rg"
LOCATION="westeurope"
BICEP_FILE="infrastructure/bicep/main.bicep"
PARAMS_FILE="infrastructure/bicep/main.bicepparam"

echo "==> Resource group aanmaken (als die nog niet bestaat)..."
az group create \
  --name "$RESOURCE_GROUP" \
  --location "$LOCATION" \
  --output table

echo "==> Bicep valideren..."
az deployment group validate \
  --resource-group "$RESOURCE_GROUP" \
  --template-file "$BICEP_FILE" \
  --parameters "$PARAMS_FILE"

echo "==> Infrastructuur deployen..."
az deployment group create \
  --resource-group "$RESOURCE_GROUP" \
  --template-file "$BICEP_FILE" \
  --parameters "$PARAMS_FILE" \
  --name "healthbridge-deploy-$(date +%Y%m%d%H%M%S)" \
  --output table

echo ""
echo "==> Deployment outputs:"
az deployment group show \
  --resource-group "$RESOURCE_GROUP" \
  --name "$(az deployment group list --resource-group $RESOURCE_GROUP --query '[0].name' -o tsv)" \
  --query properties.outputs \
  --output table

echo ""
echo "Klaar. Volgende stap: container image bouwen en pushen naar ACR."
echo "  cd app && docker build -t healthbridge-app ."
echo "  az acr login --name <acrName>"
echo "  docker tag healthbridge-app <acrLoginServer>/healthbridge-app:latest"
echo "  docker push <acrLoginServer>/healthbridge-app:latest"
