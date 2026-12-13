#!/bin/sh
set -e

if [ -z "$DB_USER" ]; then
    echo "Error: variable DB_USER missing" >&2
    exit 1
fi

if [ ! -f /run/secrets/db_password ]; then
    echo "Error: secret db_password missing" >&2
    exit 1
fi
DB_PASS=$(cat /run/secrets/db_password)

if [ -z "$DB_NAME" ]; then
    echo "Error: variable DB_NAME missing" >&2
    exit 1
fi


# Inizializzazione: solo se non è già stata fatta
if [ ! -d /var/lib/mysql/mysql ]; then
    echo "First start: initialization"
    mariadb-install-db --user=mysql --datadir=/var/lib/mysql
    mariadbd --bootstrap <<EOF
    FLUSH PRIVILEGES;

    # 2. Remove anonymous users
    DROP USER IF EXISTS ''@'localhost';
    DROP USER IF EXISTS ''@'$(hostname)';

    # 3. Remove the test database and its privileges
    DROP DATABASE IF EXISTS test;
    DELETE FROM mysql.db WHERE Db='test' OR Db='test\_%';

    # 4. Create the WordPress database
    CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\`;

    # 5. Create the user and grant privileges on that database only
    CREATE USER IF NOT EXISTS '${DB_USER}'@'%' IDENTIFIED BY '${DB_PASS}';
    GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'%';

    # 6. Reload privileges
    FLUSH PRIVILEGES;
EOF
else
    echo "Already initialized"
fi

echo "starting MariaDB"
exec mariadbd
