# Developer documentation

This guide is for a developer who sets up, builds and works on the project. For day-to-day use, see [USER_DOC.md](USER_DOC.md).

## Set up the environment from scratch

### Prerequisites

- A Linux virtual machine (Debian, for example) with:
  - **Docker Engine**
  - the **Docker Compose plugin**, which provides `docker compose`
  - **make** and **git**
- Your user in the `docker` group, so you can run Docker without `sudo`:
  ```bash
  sudo usermod -aG docker $USER   # then log out and back in
  ```
- `sudo` rights, for `make fclean`
- A home folder at `/home/pecastro`, which owns the data folder. If your login is different, change `LOGIN` in the `Makefile` and the two `device:` paths in `srcs/docker-compose.yml`.

### Get the code

```bash
git clone <repository-url> inception
cd inception
```

### Configuration files

Two things are deliberately **not in Git**, because they are personal to each machine or contain credentials. Create them by hand.

**1. `srcs/.env`** holds the non-secret settings: domain, database name, usernames and emails. Create it from the committed template, then fill in your own values:

```bash
cp srcs/.env.example srcs/.env
```

`srcs/.env.example` lists every variable the stack needs, with placeholder values. The admin username must not contain `admin` or `administrator`.

**2. `secrets/`**, at the root of the repository, holds one password per file. Each file contains **only the password**, with no `KEY=` prefix:

```bash
mkdir secrets
printf '%s' 'choose-a-password' > secrets/db_password.txt
printf '%s' 'choose-a-password' > secrets/db_root_password.txt
printf '%s' 'choose-a-password' > secrets/wp_admin_password.txt
printf '%s' 'choose-a-password' > secrets/wp_user_password.txt
chmod 600 secrets/*
```

| File | Used by | For |
|---|---|---|
| `db_password.txt` | mariadb, wordpress | the WordPress database user (`MYSQL_USER`) |
| `db_root_password.txt` | mariadb | MariaDB's root account |
| `wp_admin_password.txt` | wordpress | the WordPress administrator |
| `wp_user_password.txt` | wordpress | the second WordPress user |

Both `secrets/` and `.env` are listed in `.gitignore`.

### The domain

Add the domain to `/etc/hosts`, so it points to the machine:

```bash
echo '127.0.0.1 pecastro.42.fr' | sudo tee -a /etc/hosts
```

## Build and launch the project

```bash
make
```

`make` does two things:

1. Creates `/home/pecastro/data/wordpress` and `/home/pecastro/data/mariadb` if they don't exist. The named volumes need these folders.
2. Runs `docker compose -f srcs/docker-compose.yml up --build -d`, which builds the images and starts the containers in the background. `--build` rebuilds the images on every run, so a changed Dockerfile, script or config file is always included. The build cache keeps this fast when nothing changed.

On a fresh install, the containers start in this order (`depends_on`):

1. **mariadb** initializes the data folder, runs the setup SQL (database, user, root password) once, and starts `mariadbd`.
2. **wordpress** waits until MariaDB answers, installs WordPress with WP-CLI if `wp-config.php` doesn't exist yet, and starts `php-fpm83`.
3. **nginx** creates its self-signed certificate and starts NGINX on port 443.

The bonus **static** container doesn't depend on the others: it starts right away and serves its files on port 8080.

### Makefile targets

| Target | Command | Removes |
|---|---|---|
| `all` / `up` | create the data folders, then `docker compose up --build -d` | nothing |
| `stop` | `docker compose stop` | nothing (containers are only stopped) |
| `start` | `docker compose start` | nothing |
| `down` | `docker compose down` | containers, network |
| `clean` | `docker compose down --rmi all` | containers, network, images |
| `fclean` | `docker compose down --rmi all -v`, then `sudo rm -rf /home/pecastro/data` | everything, including the volumes and the data |
| `re` | `fclean`, then `all` | everything, then reinstalls |
| `logs` | `docker compose logs -f` | nothing |

## Manage the containers and volumes

Prefix Compose commands with `-f srcs/docker-compose.yml` when you run them from the repository root, or run them from `srcs/`.

**Containers**
```bash
docker ps                                  # running containers and their ports
docker compose -f srcs/docker-compose.yml ps
docker logs <name>                         # logs of one container (add -f to follow)
docker exec -it <name> sh                  # open a shell inside a container
docker exec <name> ps                      # processes; PID 1 is the service itself
docker restart <name>                      # restart one container
```

**Rebuild a single service after changing its files**
```bash
docker compose -f srcs/docker-compose.yml up --build -d <service>
```

**Inside the services**
```bash
# WordPress users
docker exec wordpress wp user list --allow-root --path=/var/www/html

# MariaDB as the WordPress user (enter the password from secrets/db_password.txt)
docker exec -it mariadb mariadb -u wpuser -p wordpress

# Check that only TLS 1.2 and 1.3 are accepted
openssl s_client -connect pecastro.42.fr:443 -tls1_2
openssl s_client -connect pecastro.42.fr:443 -tls1_3

# Bonus static site
curl -I http://pecastro.42.fr:8080
```

**Network and volumes**
```bash
docker network ls                          # the stack's network is srcs_inception
docker volume ls                           # srcs_wp_volume and srcs_db_volume
docker volume inspect srcs_wp_volume srcs_db_volume
docker compose -f srcs/docker-compose.yml config   # the compose file with .env filled in (shows the values: don't share the output)
```

**Test the restart policy**
```bash
docker exec wordpress kill 1    # crash the service from inside
docker ps                       # a few seconds later: wordpress is "Up" again
```

## Where the data is stored and how it persists

The stack uses two **Docker named volumes**, declared in `srcs/docker-compose.yml`:

| Volume | Mounted at | Contents | On the host |
|---|---|---|---|
| `wp_volume` | `/var/www/html` in **wordpress** and **nginx** | WordPress's files: core, themes, plugins, uploads, `wp-config.php` | `/home/pecastro/data/wordpress` |
| `db_volume` | `/var/lib/mysql` in **mariadb** | the database files | `/home/pecastro/data/mariadb` |

The bonus **static** container has no volume: its files are copied into its image at build time, so changing the site means rebuilding the image (`make`).

Compose prefixes the names with the project name, so `docker volume ls` shows them as `srcs_wp_volume` and `srcs_db_volume`.

Both volumes use the `local` driver with `type: none`, `o: bind` and `device: /home/pecastro/data/...`. They are still named volumes, managed by Docker, and the options only set where their data is kept on the host.

**How it persists:**

- Containers can be removed and recreated at any time (`make down`, `make clean`, a crash). The data lives on the host, so it is still there when the containers come back.
- The entrypoint scripts detect existing data: MariaDB skips its initialization when `/var/lib/mysql/mysql` exists, and WordPress skips its installation when `wp-config.php` exists. So restarting never reinstalls or overwrites the site.
- Only `make fclean` and `make re` delete the data, by removing the volumes and the folders in `/home/pecastro/data`.

**Permissions:** `/home/pecastro/data/mariadb` belongs to the `mysql` user from inside the container, which is a numeric UID on the host, so you need `sudo` to look inside it:

```bash
sudo ls -la /home/pecastro/data/mariadb
```

**A password that changed after the first install** has no effect on the existing database or site, because the passwords are only used during initialization. To apply new passwords, run `make re`, which deletes all content, or change them inside the running services.
