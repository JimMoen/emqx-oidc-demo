#!/bin/sh
set -e

# Paths
CA_CERT_SRC="/ca/ca.crt"
CA_CERT_DEST="/usr/local/share/ca-certificates/my-ca.crt"
ALPINE_CA_BUNDLE="/etc/ssl/certs/ca-certificates.crt"

# Check if the certificate is already installed
if [ -f "$CA_CERT_DEST" ]; then
    echo "Custom CA certificate already found."
else
    echo "Installing custom CA certificate..."
    # Create the directory if it doesn't exist
    mkdir -p "$(dirname "$CA_CERT_DEST")"
    # Copy the certificate
    cp "$CA_CERT_SRC" "$CA_CERT_DEST"

    # Alpine Linux specific handling
    if [ -f /etc/alpine-release ]; then
        echo "Detected Alpine Linux - installing ca-certificates package..."
        # Install ca-certificates package if not present
        if ! command -v update-ca-certificates > /dev/null 2>&1; then
            apk add --no-cache ca-certificates 2>/dev/null || true
        fi

        # Update CA certificates
        if command -v update-ca-certificates > /dev/null 2>&1; then
            update-ca-certificates
        else
            # Fallback: manually append to bundle
            echo "Manually updating CA bundle..."
            cat "$CA_CERT_SRC" >> "$ALPINE_CA_BUNDLE"
        fi
    # Debian/Ubuntu
    elif command -v update-ca-certificates > /dev/null 2>&1; then
        update-ca-certificates
    # RHEL/CentOS
    elif command -v update-ca-trust > /dev/null 2>&1; then
        update-ca-trust
    else
        echo "Warning: Could not update CA trust store - no known command found"
    fi
fi

# Execute the original command passed to the script
exec "$@"
