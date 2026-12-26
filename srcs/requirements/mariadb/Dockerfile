FROM alpine:3.24

WORKDIR /app

#installing these packages will add the main components of MariaDB to the system: mariadb-cient and mariadb-server
RUN apk add --no-cache \
	mariadb \
	mariadb-client

COPY conf/mariadb-server.cnf /etc/my.cnf.d/mariadb-server.cnf

COPY tools/mariadb.sh .

RUN chmod u+x mariadb.sh

EXPOSE 3306

ENTRYPOINT ["./mariadb.sh"]
