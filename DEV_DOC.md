# Developer documentation

## Set up the environment from scratch

### Prerequisites

- A Linux virtual machine (developed on Debian 13)
- Docker Engine and the Docker Compose plugin
  (<https://docs.docker.com/engine/install/debian/>)
- `make`, `git`, `sudo`
- Optional: the user in the `docker` group, to run Docker without `sudo`:

```bash
sudo usermod -aG docker $USER   # then log out and log in again
```

### Domain name

```bash
echo "127.0.0.1 lurossi.42.fr" | sudo tee -a /etc/hosts
```

### Configuration file: `srcs/.env`

Copy the template and fill in the values:

```bash
cp srcs/.env.example srcs/.env
```

| Variable         | Used by                | Meaning                                         |
|------------------|------------------------|-------------------------------------------------|
| `DOMAIN_NAME`    | wordpress, nginx       | Domain of the website (`lurossi.42.fr`)         |
| `DB_NAME`        | mariadb, wordpress     | Name of the WordPress database                  |
| `DB_USER`        | mariadb, wordpress     | Database user used by WordPress                 |
| `WP_TITLE`       | wordpress              | Title of the website                            |
| `WP_ADMIN_USER`  | wordpress              | Administrator login (must not contain "admin")  |
| `WP_ADMIN_EMAIL` | wordpress              | Administrator email                             |
| `WP_USER`        | wordpress              | Second user login (role: author)                |
| `WP_USER_EMAIL`  | wordpress              | Second user email                               |

### Secrets: `secrets/`

One file per password, containing only the password (no final newline, no
quotes; avoid the `'` character):

```bash
mkdir -p secrets
printf 'xxxx' > secrets/db_password.txt
printf 'xxxx' > secrets/db_root_password.txt
printf 'xxxx' > secrets/wp_admin_password.txt
printf 'xxxx' > secrets/wp_user_password.txt
```

`srcs/.env` and `secrets/` are listed in `.gitignore` and must never be
committed. `make` refuses to start if one of them is missing.

## Build and launch

```bash
make
```

The Makefile:

1. checks that `srcs/.env` and every secret file exist;
2. creates the host folders used by the volumes
   (`/home/lurossi/data/mariadb`, `/home/lurossi/data/wordpress`);
3. runs `docker compose -f srcs/docker-compose.yml up --build -d`, which builds
   the three images, creates the network and the volumes, and starts the
   containers.

On first start each entrypoint script initialises its service:

- **mariadb**: `mariadb-install-db`, then a bootstrap SQL script that removes
  anonymous users and the test database, creates the WordPress database and
  user; finally `exec mariadbd`.
- **wordpress**: waits for MariaDB (`mariadb-admin ping`, up to 60 s), then
  downloads WordPress, creates `wp-config.php`, installs the site and creates
  the second user with WP-CLI, as `www-data`; finally `exec php-fpm -F`.
- **nginx**: generates a self-signed certificate, puts the domain name in the
  configuration, checks it with `nginx -t`; finally
  `exec nginx -g 'daemon off;'`.

Every step is skipped if it has already been done, so restarts keep the data.

## Manage containers and volumes

| Command                                  | Effect                                    |
|------------------------------------------|-------------------------------------------|
| `make ps`                                | State of the containers                   |
| `make logs`                              | Follow the logs of all services           |
| `make stop` / `make start`               | Stop / restart the containers             |
| `make down`                              | Remove containers and network (data kept) |
| `make fclean`                            | Remove containers, network, images, volumes and host data |
| `make re`                                | `fclean` + `make`                         |
| `docker logs <name>`                     | Logs of one container                     |
| `docker exec -it <name> sh`              | Shell inside a running container          |
| `docker exec -it mariadb mariadb`        | SQL client as MariaDB root (socket auth)  |
| `docker exec wordpress wp user list --path=/var/www/html --allow-root` | WordPress users |
| `docker volume ls` / `docker volume inspect <name>` | Inspect the named volumes      |
| `docker network inspect inception`       | Inspect the network and container IPs     |

After changing a Dockerfile, a configuration file or a script, run `make` again:
the images are rebuilt (`--build`) and the containers recreated.

## Where the data is stored and how it persists

| Volume           | Mounted in                                   | Host folder                    |
|------------------|----------------------------------------------|--------------------------------|
| `mariadb_data`   | `mariadb:/var/lib/mysql`                     | `/home/lurossi/data/mariadb`   |
| `wordpress_data` | `wordpress:/var/www/html`, `nginx:/var/www/html` (read-only) | `/home/lurossi/data/wordpress` |

Both are **named volumes** created by Compose with the `local` driver and the
options `type: none`, `o: bind`, `device: <host folder>`, so their content is
stored in the chosen host folders.

- Removing containers (`make down`) does not touch the data.
- `docker compose down -v` removes the volume objects, but not the files in the
  host folders; `make fclean` also deletes those folders (with `sudo`, because
  the files belong to the users of the containers, e.g. UID 100).
- The entrypoint scripts detect existing data
  (`/var/lib/mysql/mysql`, `wp-config.php`, `wp core is-installed`) and skip the
  initialisation, so the website survives restarts and rebuilds.
- The TLS certificate is not persistent: it is regenerated when the nginx
  container is recreated.
