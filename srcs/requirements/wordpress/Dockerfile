FROM alpine:3.24

WORKDIR /app

RUN apk add --no-cache \
	php83 \
	php83-fpm \
	php83-mysqli \
	php83-phar \
	php83-mbstring \
	php83-zip \
	php83-tokenizer \
	mariadb-client && \
	wget -O /usr/local/bin/wp https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar && \
	chmod u+x /usr/local/bin/wp

RUN ln -s /usr/bin/php83 /usr/bin/php

COPY conf/www.conf /etc/php83/php-fpm.d/www.conf

COPY tools/wordpress.sh .

RUN chmod u+x wordpress.sh

EXPOSE 9000

ENTRYPOINT ["./wordpress.sh"]
