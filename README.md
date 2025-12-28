# Local EMQX + Keycloak Development Environment

English | [中文](README_zh_CN.md)

---

This project sets up a local development environment using Docker Compose, which includes:
- A two-node EMQX Enterprise cluster (v4.4.x)
- A Keycloak instance for SAML/OIDC authentication
- An Nginx load balancer with TLS termination for the EMQX Dashboard

All services are configured to communicate over HTTPS using custom certificates signed by a local Certificate Authority (CA).

## Architecture

```
                                         ┌─────────────────────┐
                                         │      Keycloak       │
                                         │     (SAML IdP)      │
                                         │    172.20.0.21      │
                                         │     Port: 443       │
                                         └──────────┬──────────┘
                                                    │
                          ┌─────────────────────────┼─────────────────────────┐
                          │                         │                         │
                          │               ┌─────────▼────────┐               │
                          │               │     Nginx LB      │               │
       User ────────────►│               │  emqx-cluster.io  │               │
                          │               │   172.20.0.5      │               │
                          │               │   Port: 8443      │               │
                          │               └─────────┬─────────┘               │
                          │                         │                         │
                          │         ┌───────────────┴───────────────┐         │
                          │         │                               │         │
                          │ ┌───────▼───────┐               ┌───────▼───────┐ │
                          │ │  EMQX Node1   │               │  EMQX Node2   │ │
                          │ │  172.20.0.10  │◄─────────────►│  172.20.0.11  │ │
                          │ │ Dashboard:    │    Cluster    │ Dashboard:    │ │
                          │ │    18083      │               │    18083      │ │
                          │ └───────────────┘               └───────────────┘ │
                          │                                                   │
                          │              Docker Network: 172.20.0.0/16        │
                          └───────────────────────────────────────────────────┘
```

## SAML SSO Flow

```
┌──────┐       ┌──────────┐       ┌─────────────┐       ┌───────────┐
│ User │       │ Nginx LB │       │ EMQX Nodes  │       │ Keycloak  │
└──┬───┘       └────┬─────┘       └──────┬──────┘       └─────┬─────┘
   │                │                    │                    │
   │ 1. Click       │                    │                    │
   │   "SAML Login" │                    │                    │
   │───────────────►│                    │                    │
   │                │ 2. Route to Node1  │                    │
   │                │  /api/v4/sso/saml/ │                    │
   │                │       login        │                    │
   │                │───────────────────►│ (Node1)            │
   │                │                    │                    │
   │                │ 3. Redirect to IdP │                    │
   │◄───────────────┼────────────────────│                    │
   │                │                    │                    │
   │ 4. Authenticate with Keycloak       │                    │
   │─────────────────────────────────────┼───────────────────►│
   │                │                    │                    │
   │                │                    │  5. SAML Response  │
   │◄────────────────────────────────────┼────────────────────│
   │                │                    │                    │
   │ 6. POST SAML   │                    │                    │
   │   Response to  │                    │                    │
   │   ACS endpoint │                    │                    │
   │───────────────►│                    │                    │
   │                │ 7. Route to Node2  │                    │
   │                │  /api/v4/sso/saml/ │                    │
   │                │       acs          │                    │
   │                │───────────────────►│ (Node2)            │
   │                │                    │                    │
   │                │ 8. Validate &      │                    │
   │                │    Create Session  │                    │
   │◄───────────────┼────────────────────│                    │
   │                │                    │                    │
   │ 9. Login Success (Dashboard)        │                    │
   │                │                    │                    │
```

**Routing Rules:**
- `/api/v4/sso/saml/login` → EMQX Node1 (login initiation)
- `/api/v4/sso/saml/acs` → EMQX Node2 (assertion consumer service)
- Other requests → Load balanced with ip_hash

## Prerequisites

- Docker
- Docker Compose
- OpenSSL (for certificate generation)

## Quick Start

### 1. Configure Environment

Create a `.env` file with your EMQX configuration:

```bash
# EMQX Docker image tag
EMQX_TAG="emqx/emqx-ee:4.4.33-857ac29f"
```

### 2. Generate Certificates

Run the certificate generation script to create CA and server certificates:

```bash
./gen-certs.sh
```

This script will generate:
- **CA Certificate**: `keycloak-certs/ca.crt` and `keycloak-certs/ca.key`
- **Nginx Certificate**: `nginx/certs/tls.crt` and `nginx/certs/tls.key`
- **Keycloak Certificate**: `keycloak-certs/tls.crt` and `keycloak-certs/tls.key`

### 3. Trust the Local CA Certificate

Add the CA certificate to your system's trust store so your browser trusts the self-signed certificates.

**macOS:**
```bash
sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain keycloak-certs/ca.crt
```

**Ubuntu/Debian:**
```bash
sudo cp keycloak-certs/ca.crt /usr/local/share/ca-certificates/emqx-ca.crt
sudo update-ca-certificates
```

**Arch Linux:**
```bash
sudo cp keycloak-certs/ca.crt /etc/ca-certificates/trust-source/anchors/emqx-ca.crt
sudo trust extract-compat
```

**Windows:**
```powershell
Import-Certificate -FilePath "keycloak-certs\ca.crt" -CertStoreLocation Cert:\LocalMachine\Root
```

### 4. Configure Hosts File

Add the following entries to your hosts file:

- **Linux/macOS**: `/etc/hosts`
- **Windows**: `C:\Windows\System32\drivers\etc\hosts`

```
127.0.0.1   emqx-cluster.io
127.0.0.1   keycloak.emqx-cluster.io
```

### 5. Start the Cluster

```bash
docker-compose up -d
```

The startup order is:
1. Keycloak starts first (with healthcheck)
2. EMQX nodes start after Keycloak is healthy
3. Nginx load balancer starts after EMQX nodes

### 6. Verify the Cluster

Check all services are running:
```bash
docker-compose ps
```

Check EMQX cluster status:
```bash
docker exec emqx-sec1 emqx_ctl cluster status
```

## Accessing Services

| Service | URL | Credentials |
|---------|-----|-------------|
| EMQX Dashboard | https://emqx-cluster.io:8443 | admin / public123 |
| Keycloak Admin | https://keycloak.emqx-cluster.io | admin / public123 |

## Troubleshooting

**Certificate errors in browser:**
- Ensure the CA certificate is properly installed in your system trust store
- Restart your browser after installing the CA certificate

**EMQX fails to connect to Keycloak:**
- Check that the healthcheck is passing: `docker-compose ps`
- Verify DNS resolution inside container: `docker exec emqx-sec1 cat /etc/hosts`

**SAML login fails with bad_digest:**
- Ensure the Keycloak signing certificate matches EMQX's expected certificate
- Check EMQX logs: `docker logs emqx-sec1`

## Stopping the Cluster

```bash
docker-compose down
```

To also remove volumes (data):
```bash
docker-compose down -v
```

---

## License

This project is for development and testing purposes only.
