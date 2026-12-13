#!/bin/sh
set -e

WP_PATH=/var/www/html
DB_HOST=mariadb

# ---------- Helpers ----------

# Stop with an error if a required variable is empty
require_var() {
    if [ -z "$2" ]; then
        echo "Error: variable $1 missing" >&2
        exit 1
    fi
}

# Print the content of a secret, or stop with an error
read_secret() {
    if [ ! -f "/run/secrets/$1" ]; then
        echo "Error: secret $1 missing" >&2
        exit 1
    fi
    cat "/run/secrets/$1"
}

# Run WP-CLI as www-data on the WordPress folder
wp_cli() {
    su-exec www-data wp --path="$WP_PATH" "$@"
}

# ---------- 1. Check configuration ----------

require_var DOMAIN_NAME "$DOMAIN_NAME"
require_var DB_NAME "$DB_NAME"
require_var DB_USER "$DB_USER"
require_var WP_TITLE "$WP_TITLE"
require_var WP_ADMIN_USER "$WP_ADMIN_USER"
require_var WP_ADMIN_EMAIL "$WP_ADMIN_EMAIL"
require_var WP_USER "$WP_USER"
require_var WP_USER_EMAIL "$WP_USER_EMAIL"

DB_PASS=$(read_secret db_password)
WP_ADMIN_PASS=$(read_secret wp_admin_password)
WP_USER_PASS=$(read_secret wp_user_password)

# The administrator name must not contain "admin" (subject rule)
case "$(echo "$WP_ADMIN_USER" | tr 'A-Z' 'a-z')" in
    *admin*)
        echo "Error: the administrator name cannot contain 'admin'" >&2
        exit 1
        ;;
esac

# ---------- 2. Wait for MariaDB ----------

echo "Waiting for MariaDB..."
tries=0
until mariadb-admin ping -h "$DB_HOST" -u "$DB_USER" -p"$DB_PASS" --silent > /dev/null 2>&1; do
    tries=$((tries + 1))
    if [ "$tries" -ge 30 ]; then
        echo "Error: MariaDB is not reachable" >&2
        exit 1
    fi
    sleep 2
done
echo "MariaDB is ready"

# ---------- 3. Install WordPress (only what is missing) ----------

# The volume folder may belong to another user: give it to www-data
chown www-data:www-data "$WP_PATH"

if [ ! -f "$WP_PATH/wp-load.php" ]; then
    echo "Downloading WordPress..."
    wp_cli core download
fi

if [ ! -f "$WP_PATH/wp-config.php" ]; then
    echo "Creating wp-config.php..."
    wp_cli config create \
        --dbname="$DB_NAME" \
        --dbuser="$DB_USER" \
        --dbpass="$DB_PASS" \
        --dbhost="$DB_HOST:3306"
fi

if ! wp_cli core is-installed > /dev/null 2>&1; then
    echo "Installing WordPress..."
    wp_cli core install \
        --url="https://$DOMAIN_NAME" \
        --title="$WP_TITLE" \
        --admin_user="$WP_ADMIN_USER" \
        --admin_password="$WP_ADMIN_PASS" \
        --admin_email="$WP_ADMIN_EMAIL" \
        --skip-email
    wp_cli user create "$WP_USER" "$WP_USER_EMAIL" \
        --role=author \
        --user_pass="$WP_USER_PASS"
else
    echo "WordPress already installed"
fi

# ---------- 4. Start PHP-FPM as PID 1 ----------

echo "Starting PHP-FPM"
exec php-fpm -F
