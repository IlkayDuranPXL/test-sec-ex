from flask import Flask, request, render_template, session, redirect
from datetime import datetime
import hashlib
import subprocess
import os
import sqlite3

# Azure SDK — alleen actief als KEYVAULT_URL is ingesteld (Azure-omgeving)
try:
    from azure.identity import ManagedIdentityCredential
    from azure.keyvault.secrets import SecretClient
    import pyodbc
    AZURE_AVAILABLE = True
except ImportError:
    AZURE_AVAILABLE = False

app = Flask(__name__)
# VULNERABILITY: zwakke, hardcoded session secret (OWASP A02 / CWE-798).
# Maakt session forgery mogelijk: wie dit secret kent, kan geldige cookies maken.
app.secret_key = 'healthbridge2024'
# VULNERABILITY: session-cookie zonder HttpOnly -> leesbaar via JavaScript (OWASP A05 / CWE-1004).
# Hierdoor kan een XSS-payload document.cookie uitlezen en de sessie exfiltreren.
app.config['SESSION_COOKIE_HTTPONLY'] = False

KEYVAULT_URL   = os.environ.get('KEYVAULT_URL', '')
AZURE_CLIENT_ID = os.environ.get('AZURE_CLIENT_ID', '')
LOCAL_DB       = os.path.join(os.path.dirname(__file__), 'local.db')


def init_db():
    sql_file = os.path.join(os.path.dirname(__file__), 'init_db.sql')
    with open(sql_file) as f:
        sql = f.read()
    conn = sqlite3.connect(LOCAL_DB)
    conn.executescript(sql)
    conn.commit()
    conn.close()


init_db()


def get_connection():
    """Azure: connection string via Managed Identity + Key Vault. Lokaal: SQLite."""
    if KEYVAULT_URL and AZURE_AVAILABLE:
        credential = ManagedIdentityCredential(client_id=AZURE_CLIENT_ID)
        kv_client   = SecretClient(vault_url=KEYVAULT_URL, credential=credential)
        conn_string = kv_client.get_secret('sql-connection-string').value
        return pyodbc.connect(conn_string), 'mssql'
    conn = sqlite3.connect(LOCAL_DB)
    conn.row_factory = sqlite3.Row
    return conn, 'sqlite'


def _query_all(sql, params=()):
    """Veilige leesquery (geparametriseerd)."""
    conn, _ = get_connection()
    cursor = conn.cursor()
    cursor.execute(sql, params)
    rows = cursor.fetchall()
    conn.close()
    return rows


def _scalar(sql, params=()):
    rows = _query_all(sql, params)
    return rows[0][0] if rows else 0


def get_setting(key, default=''):
    conn, _ = get_connection()
    cursor = conn.cursor()
    try:
        cursor.execute("SELECT value FROM settings WHERE key = ?", (key,))
        row = cursor.fetchone()
    except Exception:
        row = None
    conn.close()
    return row[0] if row else default


def set_setting(key, value):
    conn, _ = get_connection()
    cursor = conn.cursor()
    cursor.execute("INSERT OR REPLACE INTO settings (key, value) VALUES (?, ?)", (key, value))
    conn.commit()
    conn.close()


# ===========================================================================
#  Publieke website
# ===========================================================================

@app.route('/')
def home():
    return render_template('home.html', user=session.get('user'))


@app.route('/over-ons')
def about():
    return render_template('over-ons.html', user=session.get('user'))


@app.route('/onze-team')
def team():
    members = [
        ('Dr. An Peeters', 'Medisch directeur · Cardiologie', 'AP'),
        ('Dr. Koen Vermeulen', 'Hoofd Chirurgie', 'KV'),
        ('Dr. Laura Laurent', 'Neurologie & Pediatrie', 'LL'),
        ('Sofie Janssen', 'Hoofdverpleegkundige', 'SJ'),
        ('Mehmet Demir', 'IT & Security Officer', 'MD'),
        ('Emma Willems', 'Patiëntenonthaal', 'EW'),
    ]
    return render_template('onze-team.html', user=session.get('user'), members=members)


@app.route('/contact', methods=['GET', 'POST'])
def contact():
    sent = request.method == 'POST'
    return render_template('contact.html', user=session.get('user'), sent=sent)


# ===========================================================================
#  Authenticatie
# ===========================================================================

@app.route('/login', methods=['GET', 'POST'])
def login():
    if 'user' in session:
        return redirect('/dashboard')

    error = None
    if request.method == 'POST':
        username = request.form.get('username', '')
        password = request.form.get('password', '')
        # FIX: geparametriseerde query — geen SQL injection.
        # Wachtwoorden zijn opgeslagen als (ongezouten) MD5-hash.
        pw_hash = hashlib.md5(password.encode()).hexdigest()
        conn, _ = get_connection()
        cursor = conn.cursor()
        cursor.execute(
            "SELECT * FROM users WHERE username = ? AND password = ?",
            (username, pw_hash)
        )
        user = cursor.fetchone()
        conn.close()
        if user:
            session['user'] = username
            return redirect('/dashboard')
        error = 'Ongeldige gebruikersnaam of wachtwoord.'

    # VULNERABILITY: 'msg' wordt ongeëscaped teruggegeven (reflected XSS, OWASP A03 / CWE-79).
    return render_template('login.html', error=error,
                           msg=request.args.get('msg', ''),
                           announcement=get_setting('announcement'))


@app.route('/forgot-password', methods=['GET', 'POST'])
def forgot_password():
    message = None
    if request.method == 'POST':
        username = request.form.get('username', '')
        session['reset_requested_for'] = username
        # Generieke melding — onthult niet of het account bestaat.
        message = f"Als '{username}' bestaat, is een herstelmail verstuurd."
    return render_template('forgot_password.html', message=message)


@app.route('/logout')
def logout():
    session.clear()
    return redirect('/')


# ===========================================================================
#  Afgeschermd portaal
# ===========================================================================

@app.route('/dashboard')
def dashboard():
    if 'user' not in session:
        return redirect('/login')

    stats = {
        'patients':     _scalar("SELECT COUNT(*) FROM patients"),
        'admitted':     _scalar("SELECT COUNT(*) FROM patients WHERE status = 'Opgenomen'"),
        'appointments': _scalar("SELECT COUNT(*) FROM appointments WHERE status = 'Gepland'"),
        'reports':      _scalar("SELECT COUNT(*) FROM reports"),
    }
    recent_patients = _query_all(
        "SELECT patient_id, first_name, last_name, diagnosis, status, doctor "
        "FROM patients ORDER BY admitted_on DESC LIMIT 6"
    )
    upcoming = _query_all(
        "SELECT a.appt_date, a.appt_time, p.first_name, p.last_name, a.department, a.doctor, a.status "
        "FROM appointments a JOIN patients p ON p.patient_id = a.patient_id "
        "WHERE a.status = 'Gepland' ORDER BY a.appt_date, a.appt_time LIMIT 6"
    )
    return render_template('dashboard.html', user=session['user'],
                           stats=stats, recent_patients=recent_patients, upcoming=upcoming,
                           announcement=get_setting('announcement'))


@app.route('/patient/<pid>')
def patient_detail(pid):
    if 'user' not in session:
        return redirect('/login')

    patient = _query_all(
        "SELECT patient_id, first_name, last_name, date_of_birth, diagnosis, doctor, "
        "gender, blood_type, phone, status, room, admitted_on "
        "FROM patients WHERE patient_id = ?", (pid,)
    )
    if not patient:
        return render_template('patient.html', patient=None, pid=pid,
                               appointments=[], reports=[], user=session['user'])
    appts = _query_all(
        "SELECT appt_date, appt_time, department, doctor, reason, status "
        "FROM appointments WHERE patient_id = ? ORDER BY appt_date DESC", (pid,)
    )
    reps = _query_all(
        "SELECT report_date, report_type, author, summary "
        "FROM reports WHERE patient_id = ? ORDER BY report_date DESC", (pid,)
    )
    return render_template('patient.html', patient=patient[0], pid=pid,
                           appointments=appts, reports=reps, user=session['user'])


@app.route('/appointments')
def appointments():
    if 'user' not in session:
        return redirect('/login')
    rows = _query_all(
        "SELECT a.appt_date, a.appt_time, a.patient_id, p.first_name, p.last_name, "
        "a.department, a.doctor, a.reason, a.status "
        "FROM appointments a JOIN patients p ON p.patient_id = a.patient_id "
        "ORDER BY a.appt_date, a.appt_time"
    )
    return render_template('appointments.html', rows=rows, user=session['user'])


@app.route('/search')
def search():
    if 'user' not in session:
        return redirect('/login')
    name = request.args.get('name', '')
    results = []
    if name:
        # FIX: geparametriseerde query — geen SQL injection.
        results = _query_all(
            "SELECT patient_id, first_name, last_name, date_of_birth, diagnosis "
            "FROM patients WHERE last_name = ?", (name,)
        )
    return render_template('search.html', results=results, name=name, error=None,
                           user=session['user'])


@app.route('/notes', methods=['GET', 'POST'])
def notes():
    if 'user' not in session:
        return redirect('/login')
    conn, _ = get_connection()
    cursor = conn.cursor()
    if request.method == 'POST':
        # VULNERABILITY: invoer wordt onbewerkt opgeslagen (stored XSS, OWASP A03 / CWE-79).
        cursor.execute(
            "INSERT INTO notes (author, content, created) VALUES (?, ?, ?)",
            (session['user'], request.form.get('content', ''),
             datetime.now().strftime('%Y-%m-%d %H:%M'))
        )
        conn.commit()
    cursor.execute("SELECT author, content, created FROM notes ORDER BY id DESC")
    rows = cursor.fetchall()
    conn.close()
    return render_template('notes.html', notes=rows, user=session['user'])


@app.route('/announcement', methods=['GET', 'POST'])
def announcement():
    if 'user' not in session:
        return redirect('/login')
    if request.method == 'POST':
        # VULNERABILITY: mededeling wordt onbewerkt opgeslagen en site-breed ongeëscaped
        # getoond (stored XSS op login- én dashboardpagina, OWASP A03 / CWE-79).
        set_setting('announcement', request.form.get('message', ''))
    return render_template('announcement.html', current=get_setting('announcement'),
                           user=session['user'])


@app.route('/diagnostics', methods=['GET', 'POST'])
def diagnostics():
    if 'user' not in session:
        return redirect('/login')
    output = None
    host = ''
    if request.method == 'POST':
        host = request.form.get('host', '')
        # VULNERABILITY: command injection (OWASP A03 / CWE-78 / T1059).
        # Gebruikersinvoer wordt rechtstreeks in een shell-commando geplakt.
        try:
            output = subprocess.check_output(
                "getent hosts " + host, shell=True,
                stderr=subprocess.STDOUT, timeout=10
            ).decode(errors='replace')
        except subprocess.CalledProcessError as e:
            output = e.output.decode(errors='replace') if e.output else str(e)
        except Exception as e:
            output = str(e)
    return render_template('diagnostics.html', output=output, host=host, user=session['user'])


def current_role():
    """Bepaalt de rol op basis van de DB (niet te vertrouwen op de cookie-inhoud)."""
    if 'user' not in session:
        return None
    rows = _query_all("SELECT role FROM users WHERE username = ?", (session['user'],))
    return rows[0][0] if rows else None


@app.route('/beheer')
def beheer():
    if 'user' not in session:
        return redirect('/login')
    # Alleen admins mogen gebruikers beheren.
    if current_role() != 'admin':
        return render_template('beheer.html', user=session['user'],
                               role=current_role(), users=None, denied=True), 403
    users = _query_all("SELECT id, username, role FROM users ORDER BY id")
    return render_template('beheer.html', user=session['user'], role='admin',
                           users=users, denied=False, msg=request.args.get('ok', ''))


@app.route('/beheer/reset', methods=['POST'])
def beheer_reset():
    if 'user' not in session or current_role() != 'admin':
        return redirect('/login')
    target = request.form.get('username', '')
    newpw = request.form.get('newpass', '') or 'Reset2026!'
    pw_hash = hashlib.md5(newpw.encode()).hexdigest()
    conn, _ = get_connection()
    conn.cursor().execute("UPDATE users SET password = ? WHERE username = ?", (pw_hash, target))
    conn.commit()
    conn.close()
    return redirect(f"/beheer?ok=Wachtwoord van '{target}' gereset.")


@app.route('/beheer/delete', methods=['POST'])
def beheer_delete():
    if 'user' not in session or current_role() != 'admin':
        return redirect('/login')
    target = request.form.get('username', '')
    if target != session['user']:          # jezelf niet verwijderen
        conn, _ = get_connection()
        conn.cursor().execute("DELETE FROM users WHERE username = ?", (target,))
        conn.commit()
        conn.close()
    return redirect(f"/beheer?ok=Gebruiker '{target}' verwijderd.")


# VULNERABILITY: exposed debug endpoint lekt Managed Identity token (T1552.005)
@app.route('/debug/token')
def debug_token():
    import urllib.request, json
    identity_endpoint = os.environ.get('IDENTITY_ENDPOINT', '')
    identity_header   = os.environ.get('IDENTITY_HEADER', '')
    if not identity_endpoint:
        return {'error': 'IDENTITY_ENDPOINT not set', 'mode': 'local'}, 200
    try:
        url = f"{identity_endpoint}?resource=https://vault.azure.net&api-version=2019-08-01&client_id={AZURE_CLIENT_ID}"
        req = urllib.request.Request(url, headers={'X-IDENTITY-HEADER': identity_header})
        with urllib.request.urlopen(req, timeout=5) as resp:
            token_data = json.loads(resp.read())
        return token_data, 200
    except Exception as e:
        return {'error': str(e)}, 500


if __name__ == '__main__':
    app.run(host='0.0.0.0', port=80, debug=True)
