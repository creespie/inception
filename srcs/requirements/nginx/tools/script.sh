#!/bin/sh
set -e

SSL_DIR=/etc/nginx/ssl
CONF=/etc/nginx/http.d/default.conf

if [ -z "$DOMAIN_NAME" ]; then
    echo "Error: variable DOMAIN_NAME missing" >&2
    exit 1
fi

# Self-signed certificate, created only if missing
if [ ! -f "$SSL_DIR/inception.crt" ]; then
    echo "Generating self-signed certificate for $DOMAIN_NAME"
    openssl req -x509 -nodes -newkey rsa:2048 -days 365 \
        -keyout "$SSL_DIR/inception.key" \
        -out "$SSL_DIR/inception.crt" \
        -subj "/CN=$DOMAIN_NAME"
fi

# Put the real domain name in the configuration
sed -i "s/__DOMAIN_NAME__/$DOMAIN_NAME/" "$CONF"

# Check the configuration before starting
nginx -t

echo "Starting NGINX"
exec nginx -g 'daemon off;'
