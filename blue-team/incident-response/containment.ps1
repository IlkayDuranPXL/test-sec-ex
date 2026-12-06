# ============================================================
# Geautomatiseerde Containment — PHANTOM-MED incident
# NIST SP 800-61r2 Fase 3: Containment
# ============================================================
# Voert de eerste containment-acties uit na detectie van het incident.
# Volgorde: sessies intrekken → account blokkeren → IP blokkeren
#            → Logic App stoppen → credential backdoor verwijderen
#
# Gebruik:
#   Connect-AzAccount
#   Connect-MgGraph -Scopes "User.ReadWrite.All","Application.ReadWrite.All"
#   .\blue-team\incident-response\containment.ps1 `
#       -CompromisedUPN "slachtoffer@healthbridge.be" `
#       -AttackerIP "185.220.101.42" `
#       -MaliciousLogicApp "healthbridge-backup-sync" `
#       -BackdoorSPId "<objectId-van-service-principal>"

param(
    [Parameter(Mandatory)][string]$CompromisedUPN,
    [Parameter(Mandatory)][string]$AttackerIP,
    [string]$ResourceGroup      = "healthbridge-lab-rg",
    [string]$SubscriptionId     = "",
    [string]$MaliciousLogicApp  = "",
    [string]$BackdoorSPId       = "",
    [string]$NSGAppsName        = "healthbridge-lab-nsg-apps",
    [string]$NSGBackendName     = "healthbridge-lab-nsg-backend"
)

$ErrorActionPreference = "Stop"
$timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"

Write-Host "============================================" -ForegroundColor Red
Write-Host " CONTAINMENT GESTART — $timestamp" -ForegroundColor Red
Write-Host "============================================" -ForegroundColor Red
Write-Host ""

# --- Stap 1: Entra ID-sessies intrekken ---
Write-Host "[1/5] Alle sessies intrekken voor: $CompromisedUPN ..." -ForegroundColor Yellow
try {
    Import-Module Microsoft.Graph.Users -ErrorAction Stop
    $user = Get-MgUser -Filter "userPrincipalName eq '$CompromisedUPN'"
    Invoke-MgInvalidateAllUserRefreshToken -UserId $user.Id
    Write-Host "      GEREED — alle refresh-tokens ingetrokken" -ForegroundColor Green
} catch {
    Write-Warning "Stap 1 mislukt: $_"
}

# --- Stap 2: Account uitschakelen ---
Write-Host "[2/5] Account uitschakelen: $CompromisedUPN ..." -ForegroundColor Yellow
try {
    Update-MgUser -UserId $user.Id -AccountEnabled:$false
    Write-Host "      GEREED — account geblokkeerd" -ForegroundColor Green
} catch {
    Write-Warning "Stap 2 mislukt: $_"
}

# --- Stap 3: Attacker-IP blokkeren via NSG ---
Write-Host "[3/5] IP $AttackerIP blokkeren in NSG ..." -ForegroundColor Yellow
try {
    foreach ($nsgName in @($NSGAppsName, $NSGBackendName)) {
        $nsg = Get-AzNetworkSecurityGroup -ResourceGroupName $ResourceGroup -Name $nsgName
        $nsg | Add-AzNetworkSecurityRuleConfig `
            -Name            "Block-AttackerIP-$($AttackerIP.Replace('.', '-'))" `
            -Priority        99 `
            -Direction       Inbound `
            -Access          Deny `
            -Protocol        "*" `
            -SourceAddressPrefix     $AttackerIP `
            -SourcePortRange         "*" `
            -DestinationAddressPrefix "*" `
            -DestinationPortRange    "*" | Out-Null
        $nsg | Set-AzNetworkSecurityGroup | Out-Null
        Write-Host "      GEREED — $nsgName bijgewerkt" -ForegroundColor Green
    }
} catch {
    Write-Warning "Stap 3 mislukt: $_"
}

# --- Stap 4: Malafide Logic App uitschakelen ---
if ($MaliciousLogicApp) {
    Write-Host "[4/5] Logic App uitschakelen: $MaliciousLogicApp ..." -ForegroundColor Yellow
    try {
        $la = Get-AzLogicApp -ResourceGroupName $ResourceGroup -Name $MaliciousLogicApp
        Set-AzLogicApp -ResourceGroupName $ResourceGroup -Name $MaliciousLogicApp `
            -State Disabled -Force
        Write-Host "      GEREED — Logic App uitgeschakeld" -ForegroundColor Green
    } catch {
        Write-Warning "Stap 4 mislukt: $_"
    }
} else {
    Write-Host "[4/5] Logic App overgeslagen (geen naam opgegeven)" -ForegroundColor Gray
}

# --- Stap 5: Backdoor-credential verwijderen van service principal ---
if ($BackdoorSPId) {
    Write-Host "[5/5] Backdoor-credential verwijderen van service principal: $BackdoorSPId ..." -ForegroundColor Yellow
    try {
        Import-Module Microsoft.Graph.Applications -ErrorAction Stop
        $credentials = Get-MgServicePrincipalKeyCredential -ServicePrincipalId $BackdoorSPId
        foreach ($cred in $credentials) {
            # Verwijder alle credentials die recent werden toegevoegd (< 24u)
            $addedRecently = ($cred.StartDateTime -gt (Get-Date).AddHours(-24))
            if ($addedRecently) {
                Remove-MgServicePrincipalKeyCredential -ServicePrincipalId $BackdoorSPId `
                    -KeyCredentialId $cred.KeyId
                Write-Host "      GEREED — credential verwijderd: $($cred.KeyId)" -ForegroundColor Green
            }
        }
    } catch {
        Write-Warning "Stap 5 mislukt: $_"
    }
} else {
    Write-Host "[5/5] SP-credential overgeslagen (geen SP-ID opgegeven)" -ForegroundColor Gray
}

Write-Host ""
Write-Host "============================================" -ForegroundColor Green
Write-Host " CONTAINMENT VOLTOOID" -ForegroundColor Green
Write-Host "============================================" -ForegroundColor Green
Write-Host ""
Write-Host "Volgende stappen (handmatig):"
Write-Host "  1. Key Vault-secrets roteren (nieuw SQL-wachtwoord)"
Write-Host "  2. Managed Identity RBAC downgraden van Contributor naar Reader"
Write-Host "  3. XSS- en command-injection-kwetsbaarheden patchen in app/app.py"
Write-Host "  4. GDPR Art. 33-melding voorbereiden (binnen 72u)"
Write-Host "  Zie: blue-team/incident-response/ir-playbook.md"
