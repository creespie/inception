*This project has been created as part of the 42 curriculum by lurossi.*

# Inception

## Description

Inception is a system administration project. The goal is to build a small web
infrastructure made of several services, each running in its own Docker
container, inside a virtual machine.

The stack serves a WordPress website over HTTPS:

```
browser ──HTTPS:443──▶ nginx ──FastCGI:9000──▶ wordpress (PHP-FPM) ──SQL:3306──▶ mariadb
```

- **nginx**: the only entry point of the infrastructure. It listens on port 443
  only, accepts TLSv1.2 and TLSv1.3 only, serves static files and forwards PHP
  requests to PHP-FPM.
- **wordpress**: WordPress with PHP-FPM (no web server). It is installed and
  configured automatically with WP-CLI on first start.
- **mariadb**: the database used by WordPress (no web server).

Each image is built from its own Dockerfile, starting from Alpine Linux 3.24
(the penultimate stable version at the time of writing). No ready-made images
are pulled except the Alpine base image.

## Instructions

### Requirements

- A Linux virtual machine with Docker Engine and the Docker Compose plugin
- `make` and `sudo`
- The domain `lurossi.42.fr` pointing to the local machine:

```bash
echo "127.0.0.1 lurossi.42.fr" | sudo tee -a /etc/hosts
```

### Configuration

Credentials are not stored in the repository. Before the first start, create:

- `srcs/.env` (copy `srcs/.env.example` and fill in the values)
- the secret files in `secrets/`:
  `db_password.txt`, `db_root_password.txt`, `wp_admin_password.txt`,
  `wp_user_password.txt`

See [DEV_DOC.md](DEV_DOC.md) for the details.

### Usage

| Command       | Effect                                                            |
|---------------|-------------------------------------------------------------------|
| `make`        | Create the data folders, build the images and start the stack     |
| `make down`   | Stop and remove the containers and the network (data is kept)     |
| `make stop`   | Stop the containers without removing them                         |
| `make start`  | Start the stopped containers                                      |
| `make ps`     | Show the state of the containers                                  |
| `make logs`   | Follow the logs of all services                                   |
| `make fclean` | Remove containers, images, volumes **and all data**               |
| `make re`     | `fclean` then `make`: full reinstallation from scratch            |

The website is then available at <https://lurossi.42.fr> (the certificate is
self-signed, so the browser shows a warning that has to be accepted).

## Project description

### Use of Docker and sources

```
.
├── Makefile                  # entry point: builds and runs everything
├── secrets/                  # passwords (ignored by git)
└── srcs/
    ├── docker-compose.yml    # services, network, volumes and secrets
    ├── .env                  # non-secret configuration (ignored by git)
    └── requirements/
        ├── mariadb/          # Dockerfile, server config, init script
        ├── wordpress/        # Dockerfile, init script
        └── nginx/            # Dockerfile, server config, start script
```

Every service follows the same pattern:

- the **Dockerfile** contains what is identical for every container: packages,
  configuration files, folders, users;
- an **entrypoint script** does what depends on the runtime state and on the
  configuration: it checks the variables and secrets, initialises the service
  only if it has not been done yet (the data lives in persistent volumes), then
  replaces itself with the service using `exec`, so that the service runs in the
  foreground as **PID 1** and receives the signals sent by Docker
  (for example `SIGTERM` on `docker stop`).

### Main design choices

- **Alpine Linux** for small images; PHP version set once with a build `ARG`.
- **MariaDB** is initialised with `mariadb-install-db` and `mariadbd --bootstrap`:
  anonymous users and the test database are removed, and the WordPress user only
  gets privileges on the WordPress database. Networking is enabled only on the
  Docker network; the port is never published on the host.
- **WordPress** is installed with WP-CLI, run as the unprivileged user
  `www-data` (via `su-exec`). The script waits for MariaDB to be ready with a
  bounded retry loop, and performs each installation step only if it is missing.
- **nginx** generates a self-signed certificate at start-up, accepts only
  TLSv1.2/TLSv1.3 and mounts the WordPress files read-only.
- All containers restart automatically (`restart: unless-stopped`).
- Logs of every service go to stdout/stderr, so they are visible with
  `docker logs` / `make logs`.

### Virtual Machines vs Docker

A **virtual machine** emulates a whole computer: a hypervisor provides virtual
hardware, and each VM boots its own operating system with its own kernel. The
isolation is strong, but every VM needs gigabytes of disk, its own memory and a
full boot.

A **Docker container** is a group of normal processes running on the **host
kernel**. The kernel isolates them with *namespaces* (each container has its own
view of processes, network, hostname, mount points and users) and limits their
resources with *cgroups*. There is no kernel and no boot: a container starts in
a fraction of a second and an image is a few megabytes. The price is a weaker
isolation: all containers share the same kernel (a container cannot run a
different OS kernel, and a kernel vulnerability affects all of them), and user
IDs are the same numbers inside and outside the container.

A container also behaves differently from a VM: it runs **one main process**
and lives exactly as long as that process. This is why services must run in the
foreground as PID 1, instead of being daemonised or kept alive with tricks such
as `tail -f`.

In this project both are used: the VM provides an isolated Linux machine, and
Docker runs the services inside it.

### Secrets vs Environment Variables

**Environment variables** are key/value pairs given to a process when it starts.
They are convenient for configuration (domain name, database name, user names),
but they are easy to leak: they are visible with `docker inspect`, inherited by
every child process, readable in `/proc/<pid>/environ` and often printed in logs
or error messages.

**Docker secrets** are delivered to the container as files mounted in
`/run/secrets/`. They are not part of the container's environment or
configuration, they are only given to the services that list them, and the
scripts read them only when needed.

In this project, non-sensitive configuration is in `srcs/.env` and every
password is a secret in `secrets/`. Both are excluded from git.

### Docker Network vs Host Network

With the **host network** (`network: host`), a container shares the network
stack of the host: its ports are opened directly on the host and there is no
isolation between the container and the machine (or between containers).

A **Docker network** (bridge) is a private virtual network created by Docker.
Each container gets its own IP address on it, and Docker provides an internal
DNS so that containers reach each other **by service name** (nginx connects to
`wordpress:9000`, WordPress connects to `mariadb:3306`), regardless of the IP
addresses, which can change on every start. Only the ports explicitly published
are reachable from outside.

This project uses one bridge network, `inception`. Only nginx publishes a port
(443); MariaDB and PHP-FPM are reachable only from inside the network.

### Docker Volumes vs Bind Mounts

A **bind mount** mounts an existing path of the host into a container
(`-v /path/on/host:/path/in/container`). It is not managed by Docker: it does
not appear in `docker volume ls`, and the container depends on the host's
directory layout.

A **named volume** is an object managed by Docker: it has a name, it is created,
inspected and removed with `docker volume` commands, and it is declared in the
Compose file independently of the containers that use it. Its data survives the
removal of the containers.

This project uses two named volumes (`mariadb_data` and `wordpress_data`). They
are configured with the `local` driver options so that their data is stored in
`/home/lurossi/data/mariadb` and `/home/lurossi/data/wordpress` on the host. They
remain named volumes managed by Docker; only the storage location is chosen.

## Resources

### Documentation

- Docker documentation: <https://docs.docker.com/>
- Dockerfile reference: <https://docs.docker.com/reference/dockerfile/>
- Compose file reference: <https://docs.docker.com/reference/compose-file/>
- Docker volumes: <https://docs.docker.com/engine/storage/volumes/>
- Docker networking: <https://docs.docker.com/engine/network/>
- Docker secrets in Compose: <https://docs.docker.com/compose/how-tos/use-secrets/>
- Alpine Linux: <https://wiki.alpinelinux.org/>
- MariaDB documentation: <https://mariadb.com/docs/>
- PHP-FPM configuration: <https://www.php.net/manual/en/install.fpm.configuration.php>
- WP-CLI commands: <https://developer.wordpress.org/cli/commands/>
- NGINX documentation: <https://nginx.org/en/docs/>
- OpenSSL `req`: <https://docs.openssl.org/master/man1/openssl-req/>

### Use of AI

An AI assistant (Claude, by Anthropic) was used throughout the project:

- as a tutor, to explain concepts (containers vs VMs, PID 1 and signals, image
  layers, volumes and mounts, Docker networking, TLS, shell scripting, SQL);
- to help interpret error messages and logs while debugging;
- to review the files written for the MariaDB service;
- to produce first drafts of the WordPress and nginx Dockerfiles and scripts,
  the Compose file, the Makefile and this documentation.

Every generated part was read, tested and modified by me, and each service was
first built and configured by hand in a test container before being automated.
