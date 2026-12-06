# Importeert alle KQL-detectieregels als Sentinel Scheduled Analytics Rules.
# Vereisten: Az PowerShell module, aangemeld via Connect-AzAccount
#
# Gebruik:
#   Connect-AzAccount
#   .\blue-team\sentinel\deploy-rules.ps1

param(
    [string]$ResourceGroup    = "healthbridge-lab-rg",
    [string]$WorkspaceName    = "healthbridge-lab-laws",
    [string]$SubscriptionId   = ""
)

if ($SubscriptionId) {
    Set-AzContext -SubscriptionId $SubscriptionId | Out-Null
}

$RulesPath = Join-Path $PSScriptRoot "kql-rules"

$RuleDefinitions = @(
    @{ File="01_aitm_phishing_signin.kql";           Name="AiTM Phishing — Verdachte sessie-cookie hergebruik";   Severity="High";   Tactics=@("InitialAccess","CredentialAccess"); Techniques=@("T1566","T1557"); FreqMin=5;  PeriodHr=1  },
    @{ File="02_impossible_travel.kql";              Name="Impossible Travel — Aanmelding vanuit twee locaties";   Severity="Medium"; Tactics=@("InitialAccess");                    Techniques=@("T1078");         FreqMin=15; PeriodHr=2  },
    @{ File="03_service_principal_enumeration.kql";  Name="AzureHound — Massale enumeratie Entra ID-objecten";    Severity="Medium"; Tactics=@("Discovery");                        Techniques=@("T1526");         FreqMin=10; PeriodHr=1  },
    @{ File="04_service_principal_credential_added.kql"; Name="AADInternals — Service principal credential toegevoegd"; Severity="High"; Tactics=@("Persistence");               Techniques=@("T1098");         FreqMin=5;  PeriodHr=1  },
    @{ File="05_pim_privilege_escalation.kql";       Name="PIM-misbruik — Privilege escalatie buiten kantoortijden"; Severity="High"; Tactics=@("PrivilegeEscalation");           Techniques=@("T1548");         FreqMin=5;  PeriodHr=1  },
    @{ File="06_managed_identity_imds_access.kql";   Name="Managed Identity IMDS — Token-ophaling vanuit container"; Severity="Medium"; Tactics=@("CredentialAccess");            Techniques=@("T1078");         FreqMin=5;  PeriodHr=1  },
    @{ File="07_keyvault_bulk_secret_access.kql";    Name="Key Vault — Bulk-toegang tot secrets";                 Severity="High";   Tactics=@("CredentialAccess");                Techniques=@("T1552");         FreqMin=5;  PeriodHr=1  },
    @{ File="08_logic_app_exfiltration.kql";         Name="Logic App LOLBaaS — Dataexfiltratie via Azure workflow"; Severity="High";  Tactics=@("Exfiltration");                   Techniques=@("T1537");         FreqMin=5;  PeriodHr=1  },
    @{ File="09_webapp_injection_attempt.kql";       Name="Web-app injection — XSS & command injection op patiëntenportaal"; Severity="High"; Tactics=@("InitialAccess","Execution","CredentialAccess"); Techniques=@("T1190","T1059","T1539"); FreqMin=5;  PeriodHr=1  },
    @{ File="10_session_forgery_privilege_anomaly.kql"; Name="Session forgery — geprivilegieerde actie zonder voorafgaande login"; Severity="High"; Tactics=@("DefenseEvasion","PrivilegeEscalation"); Techniques=@("T1078","T1548"); FreqMin=5;  PeriodHr=1  }
)

foreach ($rule in $RuleDefinitions) {
    $filePath = Join-Path $RulesPath $rule.File
    if (-not (Test-Path $filePath)) {
        Write-Warning "KQL-bestand niet gevonden: $filePath"
        continue
    }
    $query = Get-Content $filePath -Raw

    $body = @{
        kind       = "Scheduled"
        properties = @{
            displayName         = $rule.Name
            description         = "Automatisch geïmporteerd vanuit $($rule.File)"
            severity            = $rule.Severity
            enabled             = $true
            query               = $query
            queryFrequency      = "PT$($rule.FreqMin)M"
            queryPeriod         = "PT$($rule.PeriodHr)H"
            triggerOperator     = "GreaterThan"
            triggerThreshold    = 0
            suppressionDuration = "PT1H"
            suppressionEnabled  = $false
            tactics             = $rule.Tactics
            techniques          = $rule.Techniques
        }
    } | ConvertTo-Json -Depth 10

    $ruleId   = [guid]::NewGuid().ToString()
    $apiUrl   = "https://management.azure.com/subscriptions/$($(Get-AzContext).Subscription.Id)" +
                "/resourceGroups/$ResourceGroup/providers/Microsoft.OperationalInsights" +
                "/workspaces/$WorkspaceName/providers/Microsoft.SecurityInsights" +
                "/alertRules/$($ruleId)?api-version=2023-02-01-preview"

    $token = (Get-AzAccessToken -ResourceUrl "https://management.azure.com/").Token
    $headers = @{ Authorization = "Bearer $token"; "Content-Type" = "application/json" }

    try {
        Invoke-RestMethod -Uri $apiUrl -Method Put -Headers $headers -Body $body | Out-Null
        Write-Host "OK  $($rule.Name)" -ForegroundColor Green
    } catch {
        Write-Host "ERR $($rule.Name): $($_.Exception.Message)" -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "Klaar. Controleer de regels in Microsoft Sentinel > Analytics." -ForegroundColor Cyan
