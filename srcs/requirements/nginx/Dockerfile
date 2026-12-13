FROM alpine:3.24

RUN apk add --no-cache nginx openssl

# Folders for the certificate and for the nginx pid file
RUN mkdir -p /etc/nginx/ssl /run/nginx

COPY conf/default.conf /etc/nginx/http.d/default.conf
COPY tools/script.sh /usr/local/bin/script.sh
RUN chmod +x /usr/local/bin/script.sh

EXPOSE 443
ENTRYPOINT ["/usr/local/bin/script.sh"]
