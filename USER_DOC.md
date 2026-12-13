# User documentation

## Services provided

The stack runs a WordPress website, reachable only over HTTPS:

| Service     | Role                                                    | Reachable from          |
|-------------|---------------------------------------------------------|-------------------------|
| `nginx`     | Web server, HTTPS entry point (port 443, TLS 1.2/1.3)   | the host, port 443 only |
| `wordpress` | Runs WordPress with PHP-FPM                             | the Docker network only |
| `mariadb`   | Database storing the WordPress content and users        | the Docker network only |

The website data (database and WordPress files) is stored on the host in
`/home/lurossi/data/` and is kept when the containers are stopped or removed.

## Start and stop the project

All commands are run from the root of the repository.

| Command       | Effect                                                         |
|---------------|----------------------------------------------------------------|
| `make`        | Build (if needed) and start everything                         |
| `make stop`   | Stop the containers (they can be restarted with `make start`)  |
| `make start`  | Restart the stopped containers                                 |
| `make down`   | Stop and remove the containers; the website data is kept       |
| `make fclean` | Remove everything, **including the website data** (asks for the sudo password) |
| `make re`     | Remove everything and reinstall from scratch                   |

The first start takes a little longer: the database is initialised and
WordPress is downloaded and installed.

## Access the website and the administration panel

- Website: <https://lurossi.42.fr>
- Administration panel: <https://lurossi.42.fr/wp-admin>

The certificate is self-signed, so the browser shows a security warning the
first time: choose "Advanced" and accept to continue.

If the address cannot be found, check that `/etc/hosts` on the machine contains:

```
127.0.0.1 lurossi.42.fr
```

Two WordPress accounts are created automatically:

- an **administrator**, who can manage the whole site;
- an **author**, who can write and publish posts.

## Locate and manage credentials

Credentials are never stored in the git repository.

| What                              | Where                                   |
|-----------------------------------|-----------------------------------------|
| Domain name, database name and user, WordPress user names and emails, site title | `srcs/.env` |
| Database user password            | `secrets/db_password.txt`               |
| Database root password            | `secrets/db_root_password.txt`          |
| WordPress administrator password  | `secrets/wp_admin_password.txt`         |
| WordPress author password         | `secrets/wp_user_password.txt`          |

Each secret file contains only the password, without a final newline.

**Important:** these values are used only during the **first** installation.
Changing them afterwards does not change the existing database or WordPress
accounts. To apply new values, either change the passwords from the WordPress
administration panel, or reinstall from scratch with `make re` (this deletes
all the website data).

## Check that the services are running

```bash
make ps
```

All three containers (`mariadb`, `wordpress`, `nginx`) must be `Up`.

```bash
make logs
```

Follows the logs of all services (exit with Ctrl+C, the services keep running).
When everything is fine, the last lines show:

- `mariadb`: `ready for connections`
- `wordpress`: `ready to handle connections`
- `nginx`: `Starting NGINX`

Quick test from the command line:

```bash
curl -k https://lurossi.42.fr
```

must print the HTML of the home page (`-k` accepts the self-signed certificate).

If a container keeps restarting or is stopped, its logs explain why:

```bash
docker logs <container-name>
```
