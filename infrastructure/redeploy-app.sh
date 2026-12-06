#!/usr/bin/env bash
# ==========================================================================
# redeploy-app.sh — Herbouw het container-image en rol de nieuwe code uit
# naar de HealthBridge App Service (Azure).
#
# Nodig omdat de App Service een Docker-container uit ACR draait: een
# 'git push' naar GitHub update Azure NIET. Je moet het image herbouwen,
# naar ACR pushen en de web-app herstarten.
#
# Vereisten: Azure CLI aangemeld (az login).
# Gebruik:   bash infrastructure/redeploy-app.sh
# ==========================================================================
set -euo pipefail

RESOURCE_GROUP="healthbridge-lab-rg"
ACR_NAME="healthbridgelabacr"
APP_NAME="healthbridge-lab-app"
IMAGE="healthbridge-app:latest"
ACR_LOGIN_SERVER="${ACR_NAME}.azurecr.io"

echo "==> Image bouwen in ACR (${ACR_NAME}) vanuit ./app ..."
# az acr build bouwt in de cloud — geen lokale Docker nodig.
az acr build --registry "$ACR_NAME" --image "$IMAGE" ./app

echo "==> App Service naar het nieuwe image laten wijzen ..."
az webapp config container set \
  --name "$APP_NAME" \
  --resource-group "$RESOURCE_GROUP" \
  --container-image-name "${ACR_LOGIN_SERVER}/${IMAGE}" \
  --output table

echo "==> App Service herstarten (nieuwe container pullen) ..."
az webapp restart --name "$APP_NAME" --resource-group "$RESOURCE_GROUP"

echo ""
echo "Klaar. Geef Azure ~1-2 min en controleer dan:"
echo "  curl -s -o /dev/null -w '%{http_code}\\n' https://${APP_NAME}.azurewebsites.net/beheer"
echo "  (302 = route bestaat en vereist login; 404 = oude image draait nog)"
