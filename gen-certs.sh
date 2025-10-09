#!/bin/bash
#
# This script automates the generation of a Root CA and server certificates
# for Nginx and Keycloak for the local development environment.
# It ensures that server certificates are always freshly regenerated.
#

set -e

# --- Configuration ---
# Directories
NGINX_CERTS_DIR="nginx/certs"
KEYCLOAK_CERTS_DIR="keycloak-certs"

# CA Config
CA_KEY="$KEYCLOAK_CERTS_DIR/ca.key"
CA_CERT="$KEYCLOAK_CERTS_DIR/ca.crt"
CA_SUBJ="/CN=MyTestCA"

# Nginx Cert Config
NGINX_KEY="$NGINX_CERTS_DIR/tls.key"
NGINX_CERT="$NGINX_CERTS_DIR/tls.crt"
NGINX_CN="emqx-cluster.io"
NGINX_IP="172.20.0.5"

# Keycloak Cert Config
KEYCLOAK_KEY="$KEYCLOAK_CERTS_DIR/tls.key"
KEYCLOAK_CERT="$KEYCLOAK_CERTS_DIR/tls.crt"
KEYCLOAK_CN="keycloak.emqx-cluster.io"


# --- Main Logic ---
echo "--- Setting up certificate directories ---"
mkdir -p "$NGINX_CERTS_DIR" "$KEYCLOAK_CERTS_DIR"

# 1. Generate Root CA (if it doesn't exist)
if [ -f "$CA_CERT" ]; then
  echo "Found existing CA certificate, skipping CA generation."
else
  echo "--- Generating new Root CA ---"
  openssl req -x509 -newkey rsa:4096 -keyout "$CA_KEY" -out "$CA_CERT" -days 3650 -nodes -subj "$CA_SUBJ"
  echo "New CA generated."
fi

# Clean up previous server certs and serial file to ensure a clean run
echo "--- Cleaning up old server certificates and .srl file ---"
rm -f "$NGINX_KEY" "$NGINX_CERT" "$NGINX_CERTS_DIR/tls.csr"
rm -f "$KEYCLOAK_KEY" "$KEYCLOAK_CERT" "$KEYCLOAK_CERTS_DIR/tls.csr"
rm -f "$KEYCLOAK_CERTS_DIR/ca.srl"

# 2. Generate Nginx Certificate
echo "--- Force-regenerating Nginx server certificate ---"
cat > openssl-nginx.cnf <<EOL
[req]
distinguished_name = req_distinguished_name
req_extensions = v3_req
prompt = no
[req_distinguished_name]
CN = ${NGINX_CN}
[v3_req]
subjectAltName = @alt_names
[alt_names]
DNS.1 = ${NGINX_CN}
IP.1 = ${NGINX_IP}
EOL

openssl req -new -nodes -newkey rsa:2048 -keyout "$NGINX_KEY" -out "$NGINX_CERTS_DIR/tls.csr" -config openssl-nginx.cnf
openssl x509 -req -in "$NGINX_CERTS_DIR/tls.csr" -CA "$CA_CERT" -CAkey "$CA_KEY" -CAcreateserial -out "$NGINX_CERT" -days 365 -sha256 -extfile openssl-nginx.cnf -extensions v3_req
echo "Nginx certificate signed."

# 3. Generate Keycloak Certificate
echo "--- Force-regenerating Keycloak server certificate ---"
cat > openssl-keycloak.cnf <<EOL
[req]
distinguished_name = req_distinguished_name
req_extensions = v3_req
prompt = no
[req_distinguished_name]
CN = ${KEYCLOAK_CN}
[v3_req]
subjectAltName = @alt_names
[alt_names]
DNS.1 = ${KEYCLOAK_CN}
DNS.2 = keycloak
DNS.3 = localhost
EOL

openssl req -new -nodes -newkey rsa:2048 -keyout "$KEYCLOAK_KEY" -out "$KEYCLOAK_CERTS_DIR/tls.csr" -config openssl-keycloak.cnf
openssl x509 -req -in "$KEYCLOAK_CERTS_DIR/tls.csr" -CA "$CA_CERT" -CAkey "$CA_KEY" -CAcreateserial -out "$KEYCLOAK_CERT" -days 365 -sha256 -extfile openssl-keycloak.cnf -extensions v3_req
echo "Keycloak certificate signed."

# 4. Clean up temporary files
echo "--- Cleaning up temporary config and CSR files ---"
rm "$NGINX_CERTS_DIR/tls.csr" openssl-nginx.cnf
rm "$KEYCLOAK_CERTS_DIR/tls.csr" openssl-keycloak.cnf

echo ""
echo "✅ All certificates have been regenerated successfully."
