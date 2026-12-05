using './main.bicep'

param location = 'francecentral'
param projectName = 'healthbridge'
param environment = 'lab'

// Stel dit in via environment variabele of Azure CLI prompt:
// az deployment group create ... --parameters sqlAdminPassword=$SQL_ADMIN_PASSWORD
param sqlAdminPassword = readEnvironmentVariable('SQL_ADMIN_PASSWORD')
