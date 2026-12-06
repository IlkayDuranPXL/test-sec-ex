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
    doctor        TEXT NOT NULL,
    gender        TEXT,
    blood_type    TEXT,
    phone         TEXT,
    status        TEXT,
    room          TEXT,
    admitted_on   TEXT
);

CREATE TABLE IF NOT EXISTS appointments (
    id         INTEGER PRIMARY KEY,
    patient_id TEXT NOT NULL,
    appt_date  TEXT NOT NULL,
    appt_time  TEXT NOT NULL,
    doctor     TEXT NOT NULL,
    department TEXT NOT NULL,
    reason     TEXT,
    status     TEXT
);

CREATE TABLE IF NOT EXISTS reports (
    id          INTEGER PRIMARY KEY,
    patient_id  TEXT NOT NULL,
    report_date TEXT NOT NULL,
    report_type TEXT NOT NULL,
    author      TEXT NOT NULL,
    summary     TEXT
);

-- Teamberichten / notities (injectiepunt voor stored XSS)
CREATE TABLE IF NOT EXISTS notes (
    id      INTEGER PRIMARY KEY,
    author  TEXT NOT NULL,
    content TEXT NOT NULL,
    created TEXT NOT NULL
);

-- Site-brede instellingen; 'announcement' wordt ongeëscaped getoond (stored XSS)
CREATE TABLE IF NOT EXISTS settings (
    key   TEXT PRIMARY KEY,
    value TEXT
);

-- Testgebruikers — wachtwoorden als ONGEZOUTEN MD5-hash opgeslagen.
-- VULNERABILITY: MD5 zonder salt is snel te kraken met een woordenlijst (OWASP A02 / CWE-916).
INSERT OR IGNORE INTO users (username, password, role) VALUES
    ('admin',        '0192023a7bbd73250516f069df18b500', 'admin'),
    ('dr.peeters',   'c7458a2fd443feb6f0d66cdebd15412b', 'doctor'),
    ('dr.vermeulen', 'ee66f262398905c3920a95b99a486734', 'doctor'),
    ('dr.laurent',   '96ea83c16d69db9ba5a14eb2a8cd515e', 'doctor'),
    ('nurse01',      '012c9996efc69485eb74147e6563ab6b', 'nurse'),
    ('nurse02',      '99a22f1968e09b2257b4b7441ea01281', 'nurse'),
    ('receptie',     '4eabd4c37d8aa2c5dcb4d9495bb20f7e', 'user');

-- Neppatiënten
INSERT OR IGNORE INTO patients
    (patient_id, first_name, last_name, date_of_birth, diagnosis, doctor, gender, blood_type, phone, status, room, admitted_on) VALUES
    ('P-001','Jan','Janssen','1965-03-14','Hypertensie','dr.peeters','M','A+','0477 12 34 56','Opgenomen','K-204','2026-12-01'),
    ('P-002','Marie','Dubois','1978-11-02','Diabetes type 2','dr.peeters','V','O-','0498 23 45 67','Poliklinisch','—','2026-11-28'),
    ('P-003','Luc','Martens','1990-07-22','Astma','dr.laurent','M','B+','0471 34 56 78','Poliklinisch','—','2026-11-30'),
    ('P-004','Sophie','Claes','1955-01-30','Hartfalen','dr.peeters','V','AB+','0486 45 67 89','Opgenomen','K-112','2026-11-25'),
    ('P-005','Ahmed','Benali','2001-05-18','Fractuur onderarm','dr.vermeulen','M','A-','0455 56 78 90','Ontslagen','—','2026-11-20'),
    ('P-006','Emma','Willems','1988-09-09','Migraine','dr.laurent','V','O+','0470 67 89 01','Poliklinisch','—','2026-12-02'),
    ('P-007','Thomas','Peeters','1972-04-27','COPD','dr.peeters','M','A+','0499 78 90 12','Opgenomen','K-208','2026-12-03'),
    ('P-008','Fatima','El Amrani','1995-12-15','Anemie','dr.vermeulen','V','B-','0468 89 01 23','Poliklinisch','—','2026-12-01'),
    ('P-009','Nicolas','Lemmens','1960-06-03','Nierfalen','dr.peeters','M','O+','0477 90 12 34','Opgenomen','K-115','2026-11-29'),
    ('P-010','Laura','Maes','2008-02-20','Appendicitis','dr.vermeulen','V','A+','0485 01 23 45','Ontslagen','—','2026-11-22'),
    ('P-011','David','Goossens','1983-10-11','Rugklachten','dr.laurent','M','AB-','0472 11 22 33','Poliklinisch','—','2026-12-04'),
    ('P-012','Julie','Wouters','1991-08-07','Zwangerschapscontrole','dr.vermeulen','V','O+','0496 22 33 44','Poliklinisch','—','2026-12-04'),
    ('P-013','Mohammed','Haddad','1958-11-19','Diabetes type 1','dr.peeters','M','B+','0457 33 44 55','Opgenomen','K-203','2026-11-27'),
    ('P-014','Charlotte','Jacobs','1975-03-25','Schildklierafwijking','dr.laurent','V','A-','0470 44 55 66','Poliklinisch','—','2026-12-03'),
    ('P-015','Pieter','Mertens','1969-07-30','Hartritmestoornis','dr.peeters','M','O-','0488 55 66 77','Opgenomen','K-110','2026-12-02'),
    ('P-016','Aya','Yılmaz','2003-01-12','Allergische reactie','dr.vermeulen','V','A+','0466 66 77 88','Ontslagen','—','2026-11-24'),
    ('P-017','Kevin','De Smet','1986-05-05','Knieletsel','dr.laurent','M','B-','0475 77 88 99','Poliklinisch','—','2026-12-05'),
    ('P-018','Ines','Van Damme','1998-09-28','Depressie','dr.vermeulen','V','O+','0497 88 99 00','Poliklinisch','—','2026-12-01'),
    ('P-019','Robert','Simons','1948-12-02','Dementie','dr.peeters','M','A+','0459 99 00 11','Opgenomen','K-301','2026-11-18'),
    ('P-020','Nora','Bakkali','2011-06-16','Astma','dr.laurent','V','AB+','0470 10 20 30','Poliklinisch','—','2026-12-04'),
    ('P-021','Dylan','Vandenberghe','1993-04-14','Pneumonie','dr.vermeulen','M','O+','0486 20 30 40','Opgenomen','K-206','2026-12-03'),
    ('P-022','Lotte','Hermans','1981-02-08','Hypothyreoïdie','dr.peeters','V','A-','0472 30 40 50','Poliklinisch','—','2026-12-02'),
    ('P-023','Sam','Verhoeven','1966-10-21','Gastritis','dr.laurent','M','B+','0498 40 50 60','Ontslagen','—','2026-11-21'),
    ('P-024','Zeynep','Demir','2005-08-03','Scoliose','dr.vermeulen','V','O+','0465 50 60 70','Poliklinisch','—','2026-12-05');

-- Afspraken (expliciete id's zodat INSERT OR IGNORE idempotent is)
INSERT OR IGNORE INTO appointments (id, patient_id, appt_date, appt_time, doctor, department, reason, status) VALUES
    (1,'P-001','2026-12-07','09:00','dr.peeters','Cardiologie','Controle bloeddruk','Gepland'),
    (2,'P-002','2026-12-07','09:30','dr.peeters','Endocrinologie','Diabetesopvolging','Gepland'),
    (3,'P-006','2026-12-07','10:15','dr.laurent','Neurologie','Migraine-evaluatie','Gepland'),
    (4,'P-011','2026-12-07','11:00','dr.laurent','Orthopedie','MRI-bespreking','Gepland'),
    (5,'P-012','2026-12-07','13:30','dr.vermeulen','Gynaecologie','Echografie','Gepland'),
    (6,'P-017','2026-12-08','08:45','dr.laurent','Orthopedie','Kniescan','Gepland'),
    (7,'P-014','2026-12-08','10:00','dr.laurent','Endocrinologie','Schildkliercontrole','Gepland'),
    (8,'P-024','2026-12-08','14:00','dr.vermeulen','Orthopedie','Scoliose-opvolging','Gepland'),
    (9,'P-004','2026-12-06','11:30','dr.peeters','Cardiologie','Hartfalen-controle','Afgerond'),
    (10,'P-009','2026-12-06','15:00','dr.peeters','Nefrologie','Dialyse-evaluatie','Afgerond'),
    (11,'P-018','2026-12-09','09:15','dr.vermeulen','Psychiatrie','Intakegesprek','Gepland'),
    (12,'P-022','2026-12-09','10:45','dr.peeters','Endocrinologie','Bloedonderzoek','Gepland');

-- Medische rapporten (expliciete id's zodat INSERT OR IGNORE idempotent is)
INSERT OR IGNORE INTO reports (id, patient_id, report_date, report_type, author, summary) VALUES
    (1,'P-001','2026-12-01','Opnameverslag','dr.peeters','Patiënt opgenomen met verhoogde bloeddruk 170/100. Medicatie aangepast.'),
    (2,'P-004','2026-11-25','Cardiologisch verslag','dr.peeters','Echocardiografie toont verminderde ejectiefractie (35%).'),
    (3,'P-007','2026-12-03','Pulmonologisch verslag','dr.peeters','COPD GOLD-stadium III. Zuurstoftherapie gestart.'),
    (4,'P-009','2026-11-29','Nefrologisch verslag','dr.peeters','Chronische nierinsufficiëntie stadium 4. Dialyse overwogen.'),
    (5,'P-013','2026-11-27','Endocrinologisch verslag','dr.peeters','HbA1c 9,2%. Insulineschema herzien.'),
    (6,'P-015','2026-12-02','ECG-verslag','dr.peeters','Boezemfibrilleren vastgesteld. Antistolling opgestart.'),
    (7,'P-019','2026-11-18','Geriatrisch verslag','dr.peeters','Gevorderde dementie. Multidisciplinaire opvolging.'),
    (8,'P-021','2026-12-03','Radiologisch verslag','dr.vermeulen','Thoraxfoto bevestigt pneumonie rechteronderkwab.'),
    (9,'P-005','2026-11-20','Chirurgisch verslag','dr.vermeulen','Repositie fractuur onderarm, gipsimmobilisatie 6 weken.'),
    (10,'P-010','2026-11-22','Operatieverslag','dr.vermeulen','Laparoscopische appendectomie zonder complicaties.');

-- Teamberichten (seed)
INSERT OR IGNORE INTO notes (id, author, content, created) VALUES
    (1,'nurse01','Graag de dossiers van kamer K-204 vóór 12u aanvullen.','2026-12-05 08:14'),
    (2,'dr.peeters','Overleg cardiologie verplaatst naar donderdag 14u.','2026-12-05 09:40');
