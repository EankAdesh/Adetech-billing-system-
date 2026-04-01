#!/bin/bash
# First-time VPS setup for ISP Billing System
# Run once as root on a fresh Ubuntu 22.04 server:
#   curl -sL https://raw.githubusercontent.com/yourrepo/main/setup-server.sh | bash

set -e

echo "=== ISP Billing System — Server Setup ==="

# ── 1. System update ──────────────────────────────────────────
echo "→ Updating system packages..."
apt-get update -y && apt-get upgrade -y

# ── 2. Node.js 20 via nvm ─────────────────────────────────────
echo "→ Installing Node.js 20..."
curl -fsSL https://deb.nodesource.com/setup_20.x | bash -
apt-get install -y nodejs

# ── 3. PM2 ────────────────────────────────────────────────────
echo "→ Installing PM2..."
npm install -g pm2
pm2 startup systemd -u www-data --hp /var/www

# ── 4. PostgreSQL 15 ──────────────────────────────────────────
echo "→ Installing PostgreSQL 15..."
apt-get install -y postgresql postgresql-contrib
systemctl enable postgresql
systemctl start postgresql

# Create DB and user
sudo -u postgres psql <<SQL
CREATE USER ispbilling WITH PASSWORD 'CHANGE_THIS_PASSWORD';
CREATE DATABASE isp_billing OWNER ispbilling;
GRANT ALL PRIVILEGES ON DATABASE isp_billing TO ispbilling;
SQL
echo "✅ PostgreSQL ready. Remember to change the DB password!"

# ── 5. Nginx ──────────────────────────────────────────────────
echo "→ Installing Nginx..."
apt-get install -y nginx
systemctl enable nginx

# ── 6. Certbot (SSL) ──────────────────────────────────────────
echo "→ Installing Certbot..."
apt-get install -y certbot python3-certbot-nginx

# ── 7. App directory ──────────────────────────────────────────
echo "→ Setting up app directory..."
mkdir -p /var/www/isp-billing
mkdir -p /var/log/isp-billing
useradd -m -s /bin/bash deployer || true
chown -R deployer:deployer /var/www/isp-billing
chown -R deployer:deployer /var/log/isp-billing

# ── 8. Clone repo ─────────────────────────────────────────────
echo "→ Cloning repository..."
# Replace with your actual repo URL
sudo -u deployer git clone https://github.com/YOUR_USERNAME/isp-billing.git /var/www/isp-billing

# ── 9. Environment file ───────────────────────────────────────
cat > /var/www/isp-billing/server/.env <<ENV
NODE_ENV=production
PORT=3001
DATABASE_URL=postgresql://ispbilling:CHANGE_THIS_PASSWORD@localhost:5432/isp_billing
JWT_SECRET=$(openssl rand -hex 32)
MPESA_CONSUMER_KEY=your_mpesa_consumer_key
MPESA_CONSUMER_SECRET=your_mpesa_consumer_secret
MPESA_SHORTCODE=your_shortcode
MPESA_PASSKEY=your_passkey
MPESA_CALLBACK_URL=https://billing.yourisp.co.ke/api/payments/mpesa/callback
ENV
chown deployer:deployer /var/www/isp-billing/server/.env
chmod 600 /var/www/isp-billing/server/.env

# ── 10. Install dependencies and run migrations ───────────────
echo "→ Installing dependencies..."
cd /var/www/isp-billing/server && sudo -u deployer npm ci --omit=dev
sudo -u deployer npm run migrate

# Build frontend
cd /var/www/isp-billing/client && sudo -u deployer npm ci
sudo -u deployer VITE_API_URL=https://billing.yourisp.co.ke npm run build

# ── 11. Start app with PM2 ────────────────────────────────────
echo "→ Starting app with PM2..."
cd /var/www/isp-billing
sudo -u deployer pm2 start ecosystem.config.js
sudo -u deployer pm2 save

# ── 12. Nginx config ──────────────────────────────────────────
echo "→ Configuring Nginx..."
cp /var/www/isp-billing/nginx/isp-billing.conf /etc/nginx/sites-available/isp-billing
ln -sf /etc/nginx/sites-available/isp-billing /etc/nginx/sites-enabled/
rm -f /etc/nginx/sites-enabled/default
nginx -t && systemctl reload nginx

echo ""
echo "=== Setup complete! ==="
echo "Next steps:"
echo "  1. Update your domain DNS to point to this server's IP"
echo "  2. Run: certbot --nginx -d billing.yourisp.co.ke"
echo "  3. Edit /var/www/isp-billing/server/.env with real M-Pesa credentials"
echo "  4. Add GitHub secrets (see README) for CI/CD auto-deploy"
