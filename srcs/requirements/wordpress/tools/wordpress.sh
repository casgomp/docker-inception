#!/bin/sh

DB_PASSWORD=$(cat /run/secrets/db_password)
WP_ADMIN_PASSWORD=$(cat /run/secrets/wp_admin_password)
WP_USER_PASSWORD=$(cat /run/secrets/wp_user_password)

COUNTER=0
until mariadb-admin ping -h mariadb -u "$MYSQL_USER" -p"$DB_PASSWORD" --silent; do
	COUNTER=$((COUNTER + 1))
	if [ "$COUNTER" -ge 30 ]; then
		echo "MariaDB not reachable after 30 tries, giving up" >&2
		exit 1
	fi
	sleep 1
done

mkdir -p /var/www/html

if [ ! -f /var/www/html/wp-config.php ]; then
	wp core download --path=/var/www/html --allow-root && \
	wp config create --path=/var/www/html --allow-root \
		--dbname="$MYSQL_DATABASE" \
		--dbuser="$MYSQL_USER" \
		--dbpass="$DB_PASSWORD" \
		--dbhost=mariadb && \
	wp core install --path=/var/www/html --allow-root \
		--url=https://"$DOMAIN_NAME" \
		--title="$WP_TITLE" \
		--admin_user="$WP_ADMIN_USER" \
		--admin_password="$WP_ADMIN_PASSWORD" \
		--admin_email="$WP_ADMIN_EMAIL" \
		--skip-email && \
	wp user create "$WP_USER" "$WP_USER_EMAIL" \
		--role=author \
		--user_pass="$WP_USER_PASSWORD" \
		--path=/var/www/html --allow-root
fi

chown -R nobody:nobody /var/www/html

exec php-fpm83 --nodaemonize