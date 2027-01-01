# User documentation

This guide is for someone who uses or administers the stack. For setting it up from scratch, see [DEV_DOC.md](DEV_DOC.md).

## What the stack provides

The stack runs a **WordPress website** at `https://pecastro.42.fr`, with three services, each in its own container, plus a bonus static website:

| Service | What it does | Reachable from outside? |
|---|---|---|
| **nginx** | The web server and the only entry point. Serves the site over HTTPS (TLSv1.2/1.3) on port 443. | Yes, port 443 only |
| **wordpress** | WordPress with php-fpm. Runs the website's PHP code. | No |
| **mariadb** | The database that stores the posts, pages, users and settings. | No |
| **static** (bonus) | A small static showcase website, served by BusyBox `httpd`. | Yes, port 8080 only |

The website's files and the database are kept in `/home/pecastro/data`, so the content stays when the containers are stopped or removed.

## Start and stop the project

Run these from the root of the repository:

| Command | What it does | Data |
|---|---|---|
| `make` | Builds the images if needed, and starts everything in the background | kept |
| `make stop` | Stops the containers without removing them | kept |
| `make start` | Starts the stopped containers again | kept |
| `make down` | Stops and removes the containers and the network | kept |
| `make clean` | Like `down`, and also removes the images | kept |
| `make fclean` | Removes everything, **including the website and the database** (asks for your `sudo` password) | **deleted** |
| `make re` | `fclean`, then `make`: a completely fresh install | **deleted** |
| `make logs` | Shows the logs of all services live (Ctrl+C to stop watching) | kept |

On the very first start, WordPress downloads and installs itself, which takes about a minute. During that time the browser may show **403 Forbidden** and then **502 Bad Gateway**. That's normal: wait a little and reload.

## Access the website and the admin panel

- **Website:** `https://pecastro.42.fr`
- **Admin panel:** `https://pecastro.42.fr/wp-admin` (or `https://pecastro.42.fr/wp-login.php`)
- **Static website (bonus):** `http://pecastro.42.fr:8080`, plain HTTP, so no certificate warning

The certificate is self-signed, so the browser warns that the connection isn't private the first time. Accept the warning (usually under "Advanced") to continue.

The domain only works if `/etc/hosts` contains the line `127.0.0.1 pecastro.42.fr`.

## Credentials

The credentials are **not in the Git repository**. They are stored locally, in two places:

| What | Where |
|---|---|
| WordPress admin password | `secrets/wp_admin_password.txt` |
| WordPress second user's password | `secrets/wp_user_password.txt` |
| MariaDB password of the WordPress database user | `secrets/db_password.txt` |
| MariaDB root password | `secrets/db_root_password.txt` |
| Usernames, emails, database name, domain | `srcs/.env` |

There are two WordPress accounts:

- **`pecastro`**: the administrator, who can manage everything in `/wp-admin`
- **`someone`**: an author, who can write and publish posts

**Changing a password:** the passwords in `secrets/` are only used during the **first installation**. Changing a file afterwards doesn't change the password of an existing site:

- For a WordPress user, change the password in **wp-admin → Users**, and update the file to match.
- For the database passwords, the simplest way is `make re`, which reinstalls everything with the new passwords but **deletes all content**.

Keep the files in `secrets/` private, and never commit them.

## Check that the services are running

**1. Are the containers up?**
```bash
docker ps
```
You should see `nginx`, `wordpress`, `mariadb` and `static` with the status **Up**. Only `nginx` (`0.0.0.0:443->443/tcp`) and the bonus `static` (`0.0.0.0:8080->8080/tcp`) show a published port.

**2. Do the logs look healthy?**
```bash
make logs
```
- mariadb: `ready for connections`
- wordpress: `mysqld is alive`, and on the first start `WordPress installed successfully`
- nginx: no errors

**3. Does the website answer?**

Open `https://pecastro.42.fr` in the browser, or from a terminal:
```bash
curl -k -I https://pecastro.42.fr
```
`HTTP/1.1 200 OK` means the whole chain works: NGINX, WordPress and the database.

**4. Is the database up?**
```bash
docker exec mariadb mariadb-admin ping
```
The output should contain `mysqld is alive`.

**5. Does the static site answer?**
```bash
curl -I http://pecastro.42.fr:8080
```
`HTTP/1.1 200 OK` means the bonus container serves its files.

If a container crashes, Docker restarts it automatically. If something stays broken, `make down` followed by `make` restarts the stack without losing any data.
