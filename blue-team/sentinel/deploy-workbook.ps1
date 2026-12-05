# Deployt het Sentinel-workbook naar Azure Monitor Workbooks
# Vereisten: Az PowerShell module, aangemeld via Connect-AzAccount

param(
    [string]$ResourceGroup  = "healthbridge-lab-rg",
    [string]$WorkspaceName  = "healthbridge-lab-laws",
    [string]$Location       = "westeurope",
    [string]$WorkbookFile   = ".\blue-team\sentinel\workbook.json"
)

Write-Host "==> Sentinel-workbook deployen..."

$workbookId      = [guid]::NewGuid().ToString()
$workspaceId     = (Get-AzOperationalInsightsWorkspace `
    -ResourceGroupName $ResourceGroup -Name $WorkspaceName).ResourceId

$serializedData  = Get-Content $WorkbookFile -Raw

$body = @{
    location   = $Location
    kind       = "shared"
    properties = @{
        displayName    = "HealthBridge — PHANTOM-MED Aanvalstijdlijn"
        serializedData = $serializedData
        version        = "1.0"
        category       = "sentinel"
        sourceId       = $workspaceId
    }
} | ConvertTo-Json -Depth 10

$token   = (Get-AzAccessToken -ResourceUrl "https://management.azure.com/").Token
$headers = @{ Authorization = "Bearer $token"; "Content-Type" = "application/json" }
$url     = "https://management.azure.com/subscriptions/$($(Get-AzContext).Subscription.Id)" +
           "/resourceGroups/$ResourceGroup/providers/microsoft.insights" +
           "/workbooks/$($workbookId)?api-version=2022-04-01"

Invoke-RestMethod -Uri $url -Method Put -Headers $headers -Body $body | Out-Null

Write-Host "Workbook aangemaakt. Bekijk via:"
Write-Host "  Microsoft Sentinel > Workbooks > 'HealthBridge — PHANTOM-MED Aanvalstijdlijn'"
