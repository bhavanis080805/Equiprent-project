#!/bin/bash
 
set -euo pipefail
 
BUCKET="$1"
RELEASE_KEY="$2"
EXPECTED_HASH="$3"
 
WORK_DIR=$(mktemp -d)
trap 'rm -rf "$WORK_DIR"' EXIT
 
echo "Starting EquipRent deployment..."
 
# Download website from S3
aws s3 cp \
  "s3://$BUCKET/$RELEASE_KEY" \
  "$WORK_DIR/release.zip"
 
# Verify ZIP checksum
ACTUAL_HASH=$(sha256sum "$WORK_DIR/release.zip" | awk '{print $1}')
 
if [ "$ACTUAL_HASH" != "$EXPECTED_HASH" ]; then
  echo "Checksum verification failed"
  exit 1
fi
 
# Extract website
mkdir -p "$WORK_DIR/app"
 
unzip -q "$WORK_DIR/release.zip" -d "$WORK_DIR/app"
 
test -f "$WORK_DIR/app/index.html"
 
# Copy website into Nginx directory
mkdir -p /var/www/html
 
cp -a "$WORK_DIR/app/." /var/www/html/
 
# Reload Nginx
nginx -t
systemctl reload nginx
 
echo "EquipRent deployed successfully!"
 
 