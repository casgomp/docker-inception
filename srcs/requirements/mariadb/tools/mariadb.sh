#!/bin/sh

mkdir -p /run/mysqld
chown -R "mysql:mysql" "/run/mysqld"
chown -R "mysql:mysql" "/var/lib/mysql"

init_option=""

#Initialize MySQL Data Directory only if doesn't exist yet
if [ ! -d /var/lib/mysql/mysql ]; then
	mariadb-install-db \
	--user=mysql \
	--datadir=/var/lib/mysql \
	--skip-test-db

	DB_PASSWORD=$(cat /run/secrets/db_password)
	DB_ROOT_PASSWORD=$(cat /run/secrets/db_root_password)

	cat > /tmp/setup.sql <<-EOF
		CREATE DATABASE IF NOT EXISTS \`$MYSQL_DATABASE\`;
		CREATE USER IF NOT EXISTS '$MYSQL_USER'@'%' IDENTIFIED BY '$DB_PASSWORD';
		GRANT ALL PRIVILEGES ON \`$MYSQL_DATABASE\`.* TO '$MYSQL_USER'@'%';
		ALTER USER 'root'@'localhost' IDENTIFIED BY '$DB_ROOT_PASSWORD';
		FLUSH PRIVILEGES;
	EOF

	chmod 600 /tmp/setup.sql
	chown mysql:mysql /tmp/setup.sql
	init_option="--init-file=/tmp/setup.sql"
	(
		until mariadb-admin ping --silent 2>/dev/null; do
			sleep 1
		done
		rm -f /tmp/setup.sql
	) &
fi
exec mariadbd --user=mysql $init_option