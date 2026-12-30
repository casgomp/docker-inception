FROM alpine:3.24

WORKDIR /app

RUN apk add --no-cache busybox-extras

RUN mkdir -p /var/www/static

COPY ./content/ /var/www/static/

EXPOSE 8080

ENTRYPOINT ["busybox-extras", "httpd", "-f", "-p", "8080", "-h", "/var/www/static"]
