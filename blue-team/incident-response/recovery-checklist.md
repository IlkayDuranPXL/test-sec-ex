# Recovery Checklist — PHANTOM-MED
## NIST SP 800-61r2 Fase 5: Recovery

Vink elke stap af nadat deze is voltooid en gedocumenteerd.

---

### Systemen herstellen

- [ ] **SQL-wachtwoord roteren**  
  Nieuw wachtwoord instellen in Azure SQL Server en bijwerken in Key Vault secret `sql-connection-string`

- [ ] **Key Vault access policy herzien**  
  Managed Identity: `get` op specifieke secrets, niet meer `get + list` op alle

- [ ] **Managed Identity RBAC downgraden**  
  Van `Contributor` (resourcegroup-breed) naar `Storage Blob Data Reader` (storage only)  
  Bicep aanpassen: `main.bicep:71` — rol wijzigen naar specifieke least-privilege rol

- [ ] **XSS & command injection patchen** in `app/app.py`  
  Vervang f-string query door geparameteriseerde aanroep:
  ```python
  # Voor (kwetsbaar):
  query = f"SELECT * FROM patients WHERE last_name = '{name}'"
  
  # Na (veilig):
  cursor.execute("SELECT * FROM patients WHERE last_name = ?", (name,))
  ```

- [ ] **Nieuwe container-image bouwen en pushen naar ACR**
  ```bash
  docker build -t healthbridge-app ./app
  az acr login --name <acrName>
  docker tag healthbridge-app <acrLoginServer>/healthbridge-app:v2-patched
  docker push <acrLoginServer>/healthbridge-app:v2-patched
  ```

- [ ] **Container App bijwerken naar nieuw image**

- [ ] **Logic App verwijderen** (aangemaakt door aanvaller)

---

### Accounts herstellen

- [ ] Gecompromitteerd account: wachtwoord resetten
- [ ] Gecompromitteerd account: MFA-methode opnieuw registreren
- [ ] Gecompromitteerd account: heractiveren na verificatie identiteit
- [ ] Alle PIM-roltoewijzingen controleren op onbekende actoren

---

### Monitoring versterken

- [ ] Sentinel-drempelwaarden kalibreren (false positives reduceren)
- [ ] Conditional Access-beleid activeren:
  - Compliant apparaat vereist voor aanmelding
  - Aanmelding blokkeren vanuit hoog-risico landen
  - MFA verplicht bij elke aanmelding (niet alleen bij eerste apparaat)
- [ ] Logic App-monitoring uitbreiden: alert op outbound HTTP-body > 10 KB
- [ ] Container App-logs activeren in Sentinel (data connector)

---

### Compliance & rapportage

- [ ] **GDPR Art. 33** — Datalek melden bij Gegevensbeschermingsautoriteit (GBA) binnen 72u
- [ ] **GDPR Art. 34** — Betrokken patiënten inlichten (hoog risico voor rechten)
- [ ] Incidentrapport finaliseren (tijdlijn, impact, genomen maatregelen)
- [ ] ISO 27001 A.16.1.6 — Lessons Learned sessie plannen
- [ ] Penetratietest inplannen om patches te valideren

---

### Verificatie na herstel

```bash
# Verifieer dat reflected XSS niet meer reflecteert
curl "https://<containerapp-fqdn>/login?msg=<script>alert(1)</script>"
# Verwacht: payload HTML-geëscaped (&lt;script&gt;), niet uitvoerbaar

# Verifieer dat command injection geblokkeerd is
curl -X POST "https://<containerapp-fqdn>/diagnostics" --data-urlencode "host=localhost; id"
# Verwacht: geen command-output; invoer afgewezen door allowlist

# Verifieer dat Managed Identity geen Contributor meer heeft
az role assignment list --assignee <managedIdentityObjectId> --output table
# Verwacht: geen Contributor-rol op de resource group
```
