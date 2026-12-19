"""Identité jetable pour les essais locaux, hors des ressources exportées."""
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from pathlib import Path
import datetime as dt
import sys
base = Path(sys.argv[1])
key = rsa.generate_private_key(public_exponent=65537,key_size=2048)
host = 'jeu.louisconumerique.ca'
name = x509.Name([x509.NameAttribute(x509.NameOID.COMMON_NAME,host)])
now = dt.datetime.now(dt.timezone.utc)
cert = (x509.CertificateBuilder().subject_name(name).issuer_name(name).public_key(key.public_key())
        .serial_number(x509.random_serial_number()).not_valid_before(now-dt.timedelta(hours=1))
        .not_valid_after(now+dt.timedelta(days=1))
        .add_extension(x509.SubjectAlternativeName([x509.DNSName(host)]),critical=False)
        .add_extension(x509.BasicConstraints(ca=True,path_length=0),critical=True).sign(key, hashes.SHA256()))
pem = serialization.Encoding.PEM
(base/'server.key').write_bytes(key.private_bytes(pem,serialization.PrivateFormat.TraditionalOpenSSL,serialization.NoEncryption()))
(base/'server.crt').write_bytes(cert.public_bytes(pem))
