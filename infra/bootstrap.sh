#!/bin/bash
set -euo pipefail

dnf install -y nginx
cat > /usr/share/nginx/html/index.html <<'HTML'
<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><title>EquipRent</title></head>
<body><h1>EquipRent</h1><p>Nginx infrastructure is ready. Deploy the actual application through GitHub Actions.</p></body></html>
HTML
systemctl enable --now nginx
# Monitoring agents must be installed/configured separately using approved private paths.
