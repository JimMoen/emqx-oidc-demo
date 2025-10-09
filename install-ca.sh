#!/bin/sh
set -e

# Paths
CA_CERT_SRC="/ca/ca.crt"
CA_CERT_DEST="/usr/local/share/ca-certificates/my-ca.crt"

# Check if the certificate is already installed
if [ -f "$CA_CERT_DEST" ]; then
    echo "Custom CA certificate already found."
else
    echo "Installing custom CA certificate..."
    # Copy the certificate and update the trust store
    cp "$CA_CERT_SRC" "$CA_CERT_DEST"
    update-ca-certificates
fi

# Execute the original command passed to the script
exec "$@"
