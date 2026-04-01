# GitHub CI/CD Setup Guide — ISP Billing System

## Repository structure expected

```
isp-billing/
├── client/          # React frontend (Vite)
│   ├── package.json
│   └── src/
├── server/          # Node.js backend (Express)
│   ├── package.json
│   ├── index.js
│   └── migrations/
├── nginx/
│   └── isp-billing.conf
├── ecosystem.config.js
├── setup-server.sh
└── .github/
    └── workflows/
        └── deploy.yml
```

## GitHub Secrets to configure

Go to your repo → Settings → Secrets and variables → Actions → New repository secret

| Secret name      | Value                                         |
|------------------|-----------------------------------------------|
| `VPS_HOST`       | Your server IP e.g. `41.242.100.50`           |
| `VPS_USER`       | SSH user e.g. `deployer`                      |
| `VPS_SSH_KEY`    | Private SSH key (generate below)              |
| `VPS_PORT`       | SSH port, usually `22`                        |
| `VITE_API_URL`   | e.g. `https://billing.yourisp.co.ke`          |

## Generate SSH key for CI/CD

Run this on your local machine:

```bash
ssh-keygen -t ed25519 -C "github-actions-deploy" -f ~/.ssh/isp_deploy_key -N ""
```

Copy the **public key** to your server:

```bash
ssh-copy-id -i ~/.ssh/isp_deploy_key.pub deployer@YOUR_SERVER_IP
```

Copy the **private key** content into the `VPS_SSH_KEY` GitHub secret:

```bash
cat ~/.ssh/isp_deploy_key
```

## How the pipeline works

```
git push to main
      │
      ▼
  [test] ──── Run Jest tests (backend + frontend)
              Spin up PostgreSQL service container
      │
      ▼
  [build] ─── npm run build (React → /dist)
              Upload as artifact
      │
      ▼
  [deploy] ── SSH into VPS → git pull → npm ci → pm2 reload
              SCP frontend build → /var/www/isp-billing/client/dist
```

## Trigger a manual deploy

```bash
git commit --allow-empty -m "trigger deploy"
git push origin main
```

## Rollback to previous version

```bash
ssh deployer@YOUR_SERVER_IP
cd /var/www/isp-billing
git log --oneline -10          # find the commit to roll back to
git checkout COMMIT_HASH
pm2 reload isp-billing-api
```
