# Local EMQX + Keycloak Development Environment

This project sets up a local development environment using Docker Compose, which includes:
- A two-node EMQX Enterprise cluster.
- A Keycloak instance for OIDC authentication.
- An Nginx instance acting as a TLS termination proxy for the EMQX Dashboard.

All services are configured to communicate over HTTPS using custom certificates signed by a local Certificate Authority (CA).

## Prerequisites

- Docker
- Docker Compose
- An environment file `.env` with your `EMQX_TAG` and `EMQX_LICENSE`.

## Setup and Configuration

Follow these steps to get the environment running.

### 1. Generate Certificates

First, you need to generate the local CA and all the server certificates required by the services. A helper script is provided for this purpose.

Run the script to generate all certificates
```bash
./gen-certs.sh
```

### 2. Trust the Local CA Certificate

For your browser and other tools to trust the custom certificates, you must add the generated CA certificate (`keycloak-certs/ca.crt`) to your system's trust store. The steps vary depending on your operating system.

**macOS:**
```bash
sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain keycloak-certs/ca.crt
```

**Ubuntu/Debian:**
```bash
sudo cp keycloak-certs/ca.crt /usr/local/share/ca-certificates/
sudo update-ca-certificates
```

### 3. Configure Hosts File

To access the services using their domain names, you need to add the following entries to your hosts file. The file is located at `/etc/hosts` on macOS/Linux.

```
127.0.0.1   emqx-cluster.io
127.0.0.1   keycloak.emqx-cluster.io
```

### 4. Start the Services

With all configurations in place, you can now start the services using Docker Compose.

```bash
docker-compose up -d
```

## Accessing Services

- **EMQX Dashboard:** [https://emqx-cluster.io:8443](https://emqx-cluster.io:8443)
- **Keycloak Admin Console:** [https://keycloak.emqx-cluster.io/](https://keycloak.emqx-cluster.io/)
  - **Admin User:** `admin`
  - **Admin Password:** `public123` (as configured in `docker-compose.yaml`)
