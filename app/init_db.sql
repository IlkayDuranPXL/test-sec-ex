-- Database initialisatie voor HealthBridge patiëntenportaal (Azure SQL / SQLite)
-- Neppatiënten voor demonstratiedoeleinden

CREATE TABLE IF NOT EXISTS users (
    id       INTEGER PRIMARY KEY,
    username TEXT NOT NULL UNIQUE,
    password TEXT NOT NULL,
    role     TEXT NOT NULL DEFAULT 'user'
);

CREATE TABLE IF NOT EXISTS patients (
    patient_id    TEXT PRIMARY KEY,
    first_name    TEXT NOT NULL,
    last_name     TEXT NOT NULL,
    date_of_birth TEXT NOT NULL,
    diagnosis     TEXT NOT NULL,
    doctor        TEXT NOT NULL
);

-- Testgebruikers (wachtwoord in plaintext — OWASP A02 vulnerability)
INSERT OR IGNORE INTO users (username, password, role) VALUES
    ('admin',   'admin123',      'admin'),
    ('dr.peeters', 'Peeters!456', 'doctor'),
    ('nurse01', 'nurse2024',     'nurse');

-- Neppatiënten
INSERT OR IGNORE INTO patients VALUES
    ('P-001', 'Jan',    'Janssen',  '1965-03-14', 'Hypertensie',       'dr.peeters'),
    ('P-002', 'Marie',  'Dubois',   '1978-11-02', 'Diabetes type 2',   'dr.peeters'),
    ('P-003', 'Luc',    'Martens',  '1990-07-22', 'Astma',             'dr.peeters'),
    ('P-004', 'Sophie', 'Claes',    '1955-01-30', 'Hartfalen',         'dr.peeters'),
    ('P-005', 'Ahmed',  'Benali',   '2001-05-18', 'Fractuur arm',      'dr.peeters');
