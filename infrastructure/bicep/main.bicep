targetScope = 'resourceGroup'

@description('Azure regio voor alle resources')
param location string = 'westeurope'

@description('Projectnaam als prefix voor resources')
param projectName string = 'healthbridge'

@description('Omgevingslabel')
param environment string = 'lab'

@description('SQL server admin wachtwoord')
@secure()
param sqlAdminPassword string

var prefix = '${projectName}-${environment}'

// --- Netwerk ---
module network 'modules/network.bicep' = {
  name: 'deploy-network'
  params: {
    location: location
    prefix: prefix
  }
}

// --- App Service + ACR + Managed Identity ---
module containerApps 'modules/app-service.bicep' = {
  name: 'deploy-app-service'
  params: {
    location: location
    prefix: prefix
    workspaceId: sentinel.outputs.workspaceId
  }
}

// --- Azure SQL Database ---
module database 'modules/database.bicep' = {
  name: 'deploy-database'
  params: {
    location: location
    prefix: prefix
    sqlAdminPassword: sqlAdminPassword
    backendSubnetId: network.outputs.backendSubnetId
  }
}

// --- Storage Account + Key Vault ---
module storage 'modules/storage.bicep' = {
  name: 'deploy-storage'
  params: {
    location: location
    prefix: prefix
    managedIdentityPrincipalId: containerApps.outputs.managedIdentityPrincipalId
    sqlConnectionString: database.outputs.connectionString
  }
}

// --- Microsoft Sentinel + Log Analytics ---
module sentinel 'modules/sentinel.bicep' = {
  name: 'deploy-sentinel'
  params: {
    location: location
    prefix: prefix
  }
}

// INTENTIONAL MISCONFIGURATION (aanvalsscenario T1078.004):
// De Managed Identity van de Container App krijgt Contributor op de volledige resource group.
// In een echte omgeving zou dit Reader of een specifieke rol zijn.
resource overprivilegedRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, 'healthbridge-mi-contributor')
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      'b24988ac-6180-42a0-ab88-20f7382dd24c' // Contributor
    )
    principalId: containerApps.outputs.managedIdentityPrincipalId
    principalType: 'ServicePrincipal'
    description: '[LAB] Over-privileged - aanvalsscenario PHANTOM-MED (T1078.004)'
  }
}

// --- Outputs ---
output appFqdn string = containerApps.outputs.appFqdn
output acrLoginServer string = containerApps.outputs.acrLoginServer
output logAnalyticsWorkspaceId string = sentinel.outputs.workspaceId
