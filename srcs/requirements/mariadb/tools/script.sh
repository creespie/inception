#!/bin/sh
set -e

# ---------- 1. Check configuration ----------

if [ -z "$DB_NAME" ] || [ -z "$DB_USER" ]; then
    echo "Error: variable DB_NAME or DB_USER missing" >&2
    exit 1
fi

for secret in db_password db_root_password; do
    if [ ! -f "/run/secrets/$secret" ]; then
        echo "Error: secret $secret missing" >&2
        exit 1
    fi
done

DB_PASS=$(cat /run/secrets/db_password)
DB_ROOT_PASS=$(cat /run/secrets/db_root_password)

# ---------- 2. Initialise the database (first start only) ----------

if [ ! -d /var/lib/mysql/mysql ]; then
    echo "First start: initialization"
    mariadb-install-db --user=mysql --datadir=/var/lib/mysql
    mariadbd --bootstrap <<EOF
    -- Load the grant tables (required in bootstrap mode)
    FLUSH PRIVILEGES;

    -- Remove anonymous users
    DROP USER IF EXISTS ''@'localhost';
    DROP USER IF EXISTS ''@'$(hostname)';

    -- Remove the test database and its privileges
    DROP DATABASE IF EXISTS test;
    DELETE FROM mysql.db WHERE Db='test' OR Db='test\_%';

    -- Root: socket login inside the container, or password
    ALTER USER 'root'@'localhost' IDENTIFIED VIA unix_socket OR mysql_native_password USING PASSWORD('${DB_ROOT_PASS}');

    -- Create the WordPress database
    CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\`;

    -- Create the WordPress user, with privileges on that database only
    CREATE USER IF NOT EXISTS '${DB_USER}'@'%' IDENTIFIED BY '${DB_PASS}';
    GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'%';

    -- Reload privileges
    FLUSH PRIVILEGES;
EOF
else
    echo "Already initialized"
fi

# ---------- 3. Start MariaDB as PID 1 ----------

echo "Starting MariaDB"
exec mariadbd
