#!/bin/zsh
# Crea una sola vez el certificado con el que se firma Nox en este Mac. Así macOS reconoce cada versión como la misma app
# y no vuelve a pedir los permisos. No cambia los ajustes de confianza del sistema ni sirve para distribuir la app.
set -euo pipefail
NAME="Nox (firma local)"
if security find-certificate -c "$NAME" >/dev/null 2>&1; then echo "El certificado ya existe."; exit 0; fi
umask 077; TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
cat > "$TMP/c.cnf" <<C
[req]
distinguished_name=d
x509_extensions=e
prompt=no
[d]
CN=$NAME
[e]
basicConstraints=critical,CA:false
keyUsage=critical,digitalSignature
extendedKeyUsage=critical,codeSigning
C
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -config "$TMP/c.cnf" -keyout "$TMP/k.pem" -out "$TMP/c.pem" 2>/dev/null
export NOX_P12=$(/usr/bin/openssl rand -hex 16)
/usr/bin/openssl pkcs12 -export -inkey "$TMP/k.pem" -in "$TMP/c.pem" -name "$NAME" -out "$TMP/c.p12" -passout env:NOX_P12
# Solo codesign puede usar la clave, y no se puede volver a sacar del llavero.
security import "$TMP/c.p12" -k "$(security login-keychain | tr -d ' "')" -P "$NOX_P12" -x -T /usr/bin/codesign
