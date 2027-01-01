*This project has been created as part of the 42 curriculum by pecastro.*

# Inception

## Description

Inception is a system administration project from the 42 curriculum. The goal is to set up a small web infrastructure with **Docker Compose**, where every service runs in its own container, built from my own Dockerfiles on top of **Alpine Linux 3.24** (the penultimate stable Alpine release). No ready-made images from Docker Hub are used, apart from the Alpine base image.

The stack serves a **WordPress** website at `https://pecastro.42.fr`:

- **NGINX** is the only entry point, on port **443**, with **TLSv1.2 / TLSv1.3** only and a self-signed certificate.
- **WordPress + php-fpm** runs the PHP code. NGINX sends `.php` requests to it over FastCGI on port 9000.
- **MariaDB** stores the WordPress database. Only WordPress talks to it, on port 3306.

**Bonus:** a fourth container, **static**, serves a small static showcase website (HTML, CSS and a little JavaScript, no PHP) at `http://pecastro.42.fr:8080`.

The containers share a private Docker network, and two named volumes keep the website files and the database on the host in `/home/pecastro/data`, so the data survives when the containers are removed.

## Instructions

### Prerequisites

- A Linux virtual machine with **Docker Engine**, the **Docker Compose plugin** (`docker compose`) and **make**
- Your user in the `docker` group, or `sudo` rights
- `sudo` rights, which `make fclean` needs to delete the database files

### Setup

1. Clone the repository.
2. Create the files that are **not in Git** because they hold credentials:
   - `srcs/.env` with the non-secret settings
   - `secrets/` with one password per file

   The exact files and variables are listed in [DEV_DOC.md](DEV_DOC.md).
3. Point the domain to your machine by adding this line to `/etc/hosts`:
   ```
   127.0.0.1 pecastro.42.fr
   ```

### Run

```bash
make          # create the data folders, build the images, start the stack
make down     # stop and remove the containers (data is kept)
make re       # delete everything, including the data, and start fresh
```

Then open `https://pecastro.42.fr` in a browser. The certificate is self-signed, so the browser shows a warning the first time. The admin panel is at `https://pecastro.42.fr/wp-admin`.

All the Makefile targets are described in [USER_DOC.md](USER_DOC.md) and [DEV_DOC.md](DEV_DOC.md).

## Project description

### How Docker is used

Each service has its own folder in `srcs/requirements/` with a `Dockerfile`, a `conf/` folder for configuration files and a `tools/` folder for its entrypoint script. `srcs/docker-compose.yml` builds the images (each image has the same name as its service), connects them to one network, mounts the volumes and secrets, and sets the restart policy. The `Makefile` at the root drives Docker Compose.

```
.
├── Makefile
├── secrets/                  (not in Git)
└── srcs/
    ├── .env                  (not in Git)
    ├── docker-compose.yml
    └── requirements/
        ├── mariadb/    Dockerfile, conf/mariadb-server.cnf, tools/mariadb.sh
        ├── nginx/      Dockerfile, conf/nginx.conf, tools/nginx.sh
        ├── wordpress/  Dockerfile, conf/www.conf, tools/wordpress.sh
        └── static/     Dockerfile, site/ (index.html, style.css, images)   [bonus]
```

### Main design choices

- **Alpine as the base image:** small images and fast builds.
- **The service is PID 1 in every container.** Each entrypoint script does its setup, then ends with `exec`, so the real service (`nginx`, `php-fpm83`, `mariadbd`) replaces the shell and runs in the foreground. There are no `tail -f`, `sleep infinity` or `while true` loops. Docker's stop signals reach the service directly, and `restart: unless-stopped` brings a container back if its service crashes.
- **First-run setup only once.** MariaDB's script initializes the data folder and runs a setup SQL file through `mariadbd --init-file` only when the database doesn't exist yet. The file creates the WordPress database and user and sets the root password. A background job deletes that file as soon as the server answers, so no password stays in the container. WordPress's script waits until MariaDB answers, then uses **WP-CLI** to download, configure and install WordPress and create the second user, only if `wp-config.php` doesn't exist yet. On later starts, both scripts skip straight to the service.
- **TLS ends at NGINX.** NGINX creates a self-signed certificate at startup with OpenSSL and accepts only TLSv1.2 and TLSv1.3. The traffic between containers stays inside the private Docker network.
- **Passwords as Docker secrets, everything else in `.env`.** Compose mounts each secret as a file in `/run/secrets/`, and the scripts read them from there. Each service only receives the environment variables and secrets it needs.
- **Two WordPress users:** an administrator (`pecastro`, whose name doesn't contain "admin") and an author.

### Bonus: static website

The bonus service **static** is a showcase page for a fictional space traveler, written in HTML and CSS with a little JavaScript (PHP is excluded by the subject).

- **Served by BusyBox `httpd`** from Alpine's small `busybox-extras` package. It is much smaller than a full web server, needs no configuration file, and is started directly from the Dockerfile's `ENTRYPOINT` in the foreground (`-f`), so it is PID 1.
- **The site's files are copied into the image** at build time. Static files don't change while the container runs, so they need no volume. Changing the site means rebuilding the image, which `make` does.
- **Its own port, 8080**, published as `8080:8080` (the subject allows extra ports for bonuses). It is plain HTTP: it serves public static files, and NGINX stays the only entry point to WordPress. Host port 80 stays closed.
- **A click counter** shows that a static site can still be interactive: the count lives in a JavaScript variable in the visitor's browser, so a reload starts it from 0 again. Nothing is stored on the server, which only ever sends the same files.

### Virtual Machines vs Docker

A **virtual machine** emulates a whole computer. It runs its own operating system with its own kernel on top of a hypervisor, so it is strongly isolated, but it is heavy: it needs gigabytes of disk and memory, and it takes time to boot. A **Docker container** is an isolated process on the host. It shares the host's kernel and gets its isolation from Linux namespaces and cgroups, so it starts in about a second and the image only holds what the service needs. The trade-off is weaker isolation, since all containers share one kernel. In this project both are used: the project runs inside a VM, and the services run as containers inside it.

### Secrets vs Environment Variables

**Environment variables** are easy to pass and to read, but they are not private: they show up in `docker inspect`, they are visible to every process in the container, and they often end up in logs or error messages. **Docker secrets** are mounted as files in `/run/secrets/`, only into the services that list them, and they don't appear in `docker inspect`. In this project, settings that aren't sensitive (domain, database name, usernames, emails) go in `.env`, and every password is a secret. Neither the `.env` file nor the `secrets/` folder is committed to Git.

### Docker Network vs Host Network

With the **host network**, a container shares the host's network stack directly: every port it opens is open on the host, and there is no isolation between containers and the host. A **Docker bridge network**, like the `inception` network used here, gives the containers a private network of their own. They reach each other by service name (`mariadb`, `wordpress`) through Docker's internal DNS, and nothing is reachable from outside unless a port is published. In the mandatory part only NGINX publishes a port, `443`, so MariaDB and php-fpm can't be reached from outside the stack. The bonus static site publishes its own port, `8080`.

### Docker Volumes vs Bind Mounts

A **bind mount** maps any host path straight into a container. It depends on the host's folder layout, and Docker doesn't manage it. A **named volume** is created and managed by Docker: it has a name, it is listed by `docker volume ls`, and Compose creates and removes it with the stack. This project uses two named volumes, `wp_volume` for the website files and `db_volume` for the database. They are configured with the `local` driver's options (`type: none`, `o: bind`, `device: /home/pecastro/data/...`), which tell Docker where to keep the volume's data on the host. They stay named volumes managed by Docker, and only the location of their data is chosen.

## Resources

### Documentation

- [Docker documentation](https://docs.docker.com/): Dockerfile reference, Compose file reference, volumes, networking, secrets
- [Docker Compose secrets](https://docs.docker.com/compose/how-tos/use-secrets/)
- [Dockerfile best practices](https://docs.docker.com/build/building/best-practices/)
- [NGINX documentation](https://nginx.org/en/docs/): `ngx_http_ssl_module`, `ngx_http_fastcgi_module`
- [MariaDB Knowledge Base](https://mariadb.com/kb/en/): `mariadb-install-db`, server options, `CREATE USER`, `GRANT`
- [WP-CLI commands](https://developer.wordpress.org/cli/commands/): `wp core download`, `wp config create`, `wp core install`, `wp user create`
- [PHP-FPM configuration](https://www.php.net/manual/en/install.fpm.configuration.php)
- [Alpine Linux packages](https://pkgs.alpinelinux.org/packages)
- [DevOps with Docker, University of Helsinki](https://devopswithdocker.com/), the course I completed before this project

### How AI was used

I used Claude (Anthropic) as a tutor throughout the project:

- **Explanations of concepts:** images and containers, volumes, Compose networking and DNS, TLS, FastCGI, PID 1 and `exec`, MariaDB users and privileges, and the WordPress file layout.
- **Debugging:** reading error messages and logs with me, for example NGINX config syntax errors, missing PHP extensions for WP-CLI, MariaDB initialization failures, here-document indentation, and the 403/502 errors during the first install.
- **Reviewing my files:** checking my Dockerfiles, entrypoint scripts, `docker-compose.yml` and `Makefile`, and pointing out mistakes.
- **Code:** some snippets were suggested by the AI, mainly the wait loop in `wordpress.sh`, the background cleanup of the setup SQL file in `mariadb.sh`, and parts of the Makefile. I tested every one of them and can explain what it does.
- **Planning and documentation:** a day-by-day plan for the project, and a first draft of this README, `USER_DOC.md` and `DEV_DOC.md`, which I checked against my setup and edited.

I wrote and tested the services myself, step by step, and checked every suggestion against the documentation and by running it.
