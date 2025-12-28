# 本地 EMQX + Keycloak 开发环境

[English](README.md) | 中文

---

本项目使用 Docker Compose 搭建本地开发环境，包含以下组件：
- 双节点 EMQX 企业版集群 (v4.4.x)
- Keycloak 实例，用于 SAML/OIDC 认证
- Nginx 负载均衡器，为 EMQX Dashboard 提供 TLS 终结

所有服务均配置为使用本地证书颁发机构 (CA) 签名的自定义证书进行 HTTPS 通信。

## 架构图

```
                                         ┌─────────────────────┐
                                         │      Keycloak       │
                                         │     (SAML IdP)      │
                                         │    172.20.0.21      │
                                         │     端口: 443       │
                                         └──────────┬──────────┘
                                                    │
                          ┌─────────────────────────┼─────────────────────────┐
                          │                         │                         │
                          │               ┌─────────▼─────────┐               │
                          │               │     Nginx LB      │               │
       用户 ─────────────►│               │  emqx-cluster.io  │               │
                          │               │   172.20.0.5      │               │
                          │               │   端口: 8443      │               │
                          │               └─────────┬─────────┘               │
                          │                         │                         │
                          │         ┌───────────────┴───────────────┐         │
                          │         │                               │         │
                          │ ┌───────▼───────┐               ┌───────▼───────┐ │
                          │ │  EMQX 节点1   │               │  EMQX 节点2   │ │
                          │ │  172.20.0.10  │◄─────────────►│  172.20.0.11  │ │
                          │ │ Dashboard:    │    集群通信    │ Dashboard:    │ │
                          │ │    18083      │               │    18083      │ │
                          │ └───────────────┘               └───────────────┘ │
                          │                                                   │
                          │              Docker 网络: 172.20.0.0/16           │
                          └───────────────────────────────────────────────────┘
```

## SAML SSO 流程

```
┌──────┐       ┌──────────┐       ┌─────────────┐       ┌───────────┐
│ 用户 │       │ Nginx LB │       │ EMQX 节点   │       │ Keycloak  │
└──┬───┘       └────┬─────┘       └──────┬──────┘       └─────┬─────┘
   │                │                    │                    │
   │ 1. 点击        │                    │                    │
   │   "SAML 登录"  │                    │                    │
   │───────────────►│                    │                    │
   │                │ 2. 路由到节点1     │                    │
   │                │  /api/v4/sso/saml/ │                    │
   │                │       login        │                    │
   │                │───────────────────►│ (节点1)            │
   │                │                    │                    │
   │                │ 3. 重定向到 IdP    │                    │
   │◄───────────────┼────────────────────│                    │
   │                │                    │                    │
   │ 4. 在 Keycloak 进行身份认证         │                    │
   │─────────────────────────────────────┼───────────────────►│
   │                │                    │                    │
   │                │                    │  5. SAML 响应      │
   │◄────────────────────────────────────┼────────────────────│
   │                │                    │                    │
   │ 6. POST SAML   │                    │                    │
   │   响应到 ACS   │                    │                    │
   │   端点         │                    │                    │
   │───────────────►│                    │                    │
   │                │ 7. 路由到节点2     │                    │
   │                │  /api/v4/sso/saml/ │                    │
   │                │       acs          │                    │
   │                │───────────────────►│ (节点2)            │
   │                │                    │                    │
   │                │ 8. 验证并创建会话  │                    │
   │◄───────────────┼────────────────────│                    │
   │                │                    │                    │
   │ 9. 登录成功 (Dashboard)             │                    │
   │                │                    │                    │
```

**路由规则：**
- `/api/v4/sso/saml/login` → EMQX 节点1（登录发起）
- `/api/v4/sso/saml/acs` → EMQX 节点2（断言消费服务）
- 其他请求 → 使用 ip_hash 负载均衡

## 环境要求

- Docker
- Docker Compose
- OpenSSL（用于生成证书）

## 快速开始

### 1. 配置环境变量

创建 `.env` 文件，配置 EMQX 相关参数：

```bash
# EMQX Docker 镜像标签
EMQX_TAG="emqx/emqx-ee:4.4.33-857ac29f"
```

### 2. 生成证书

运行证书生成脚本，创建 CA 和服务器证书：

```bash
./gen-certs.sh
```

该脚本将生成以下证书：
- **CA 证书**: `keycloak-certs/ca.crt` 和 `keycloak-certs/ca.key`
- **Nginx 证书**: `nginx/certs/tls.crt` 和 `nginx/certs/tls.key`
- **Keycloak 证书**: `keycloak-certs/tls.crt` 和 `keycloak-certs/tls.key`

### 3. 信任本地 CA 证书

将 CA 证书添加到系统信任存储，使浏览器信任自签名证书。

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

### 4. 配置 Hosts 文件

将以下条目添加到 hosts 文件：

- **Linux/macOS**: `/etc/hosts`
- **Windows**: `C:\Windows\System32\drivers\etc\hosts`

```
127.0.0.1   emqx-cluster.io
127.0.0.1   keycloak.emqx-cluster.io
```

### 5. 启动集群

```bash
docker-compose up -d
```

启动顺序：
1. Keycloak 首先启动（带健康检查）
2. EMQX 节点在 Keycloak 健康后启动
3. Nginx 负载均衡器在 EMQX 节点启动后启动

### 6. 验证集群状态

检查所有服务运行状态：
```bash
docker-compose ps
```

检查 EMQX 集群状态：
```bash
docker exec emqx-sec1 emqx_ctl cluster status
```

## 访问服务

| 服务 | URL | 凭据 |
|------|-----|------|
| EMQX Dashboard | https://emqx-cluster.io:8443 | admin / public123 |
| Keycloak 管理控制台 | https://keycloak.emqx-cluster.io | admin / public123 |

## 故障排除

**浏览器证书错误：**
- 确保 CA 证书已正确安装到系统信任存储
- 安装 CA 证书后重启浏览器

**EMQX 无法连接 Keycloak：**
- 检查健康检查是否通过：`docker-compose ps`
- 验证容器内 DNS 解析：`docker exec emqx-sec1 cat /etc/hosts`

**SAML 登录失败，提示 bad_digest：**
- 确保 Keycloak 签名证书与 EMQX 预期的证书匹配
- 检查 EMQX 日志：`docker logs emqx-sec1`

## 停止集群

```bash
docker-compose down
```

同时删除数据卷：
```bash
docker-compose down -v
```

---

## License

This project is for development and testing purposes only.
