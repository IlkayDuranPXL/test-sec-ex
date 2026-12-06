param location string
param prefix string

@description('Resource-ID van de Log Analytics workspace (Sentinel) voor diagnostische logs')
param workspaceId string = ''

// --- User-Assigned Managed Identity ---
// Over-privileged: krijgt Contributor op resource group (zie main.bicep)
resource managedIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: '${prefix}-identity'
  location: location
}

// --- Azure Container Registry ---
resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: replace('${prefix}acr', '-', '')
  location: location
  sku: { name: 'Basic' }
  properties: {
    adminUserEnabled: true
  }
}

// ACR Pull-rechten voor de Managed Identity
resource acrPullRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(acr.id, managedIdentity.id, 'AcrPull')
  scope: acr
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '7f951dda-4ed3-4680-a7ca-43fe172d538d' // AcrPull
    )
    principalId: managedIdentity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

// --- App Service Plan (Linux, voor Docker containers) ---
resource appServicePlan 'Microsoft.Web/serverfarms@2023-01-01' = {
  name: '${prefix}-plan'
  location: location
  kind: 'linux'
  sku: {
    name: 'B1'
    tier: 'Basic'
  }
  properties: {
    reserved: true
  }
}

// --- Web App (Docker container) ---
resource webApp 'Microsoft.Web/sites@2023-01-01' = {
  name: '${prefix}-app'
  location: location
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${managedIdentity.id}': {}
    }
  }
  properties: {
    serverFarmId: appServicePlan.id
    siteConfig: {
      linuxFxVersion: 'DOCKER|mcr.microsoft.com/azuredocs/containerapps-helloworld:latest'
      alwaysOn: true
      httpLoggingEnabled: true
      detailedErrorLoggingEnabled: true
      appSettings: [
        { name: 'AZURE_CLIENT_ID',          value: managedIdentity.properties.clientId }
        { name: 'DOCKER_REGISTRY_SERVER_URL', value: 'https://${acr.properties.loginServer}' }
        { name: 'WEBSITES_PORT',             value: '80' }
      ]
    }
    httpsOnly: true
  }
}

// --- Diagnostische logs -> Log Analytics (Sentinel) ---
// Zonder deze koppeling bereiken HTTP- en consolelogs Sentinel niet en kan geen
// enkele app-laag detectieregel afgaan. Stuurt request-logs (AppServiceHTTPLogs)
// en container-stdout (AppServiceConsoleLogs/AppServiceAppLogs) naar de workspace.
resource appDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (!empty(workspaceId)) {
  name: 'send-to-sentinel'
  scope: webApp
  properties: {
    workspaceId: workspaceId
    logs: [
      { category: 'AppServiceHTTPLogs',     enabled: true }
      { category: 'AppServiceConsoleLogs',  enabled: true }
      { category: 'AppServiceAppLogs',      enabled: true }
      { category: 'AppServicePlatformLogs', enabled: true }
    ]
    metrics: [
      { category: 'AllMetrics', enabled: true }
    ]
  }
}

// --- Outputs ---
output managedIdentityId string = managedIdentity.id
output managedIdentityPrincipalId string = managedIdentity.properties.principalId
output managedIdentityClientId string = managedIdentity.properties.clientId
output acrLoginServer string = acr.properties.loginServer
output acrName string = acr.name
output appFqdn string = webApp.properties.defaultHostName
output appName string = webApp.name
