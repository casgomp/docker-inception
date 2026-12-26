FROM alpine:3.24

WORKDIR /app

RUN apk add --no-cache \
	nginx \
	openssl

COPY conf/nginx.conf /etc/nginx/nginx.conf

COPY tools/nginx.sh .

RUN chmod u+x ./nginx.sh

EXPOSE 443

ENTRYPOINT ["./nginx.sh"]
