FROM alpine:3.24

ARG PHP_VERSION=85

# PHP with the extensions WordPress and WP-CLI need,
# a MariaDB client (to check the database is ready) and su-exec
RUN apk add --no-cache \
        php${PHP_VERSION} \
        php${PHP_VERSION}-fpm \
        php${PHP_VERSION}-mysqli \
        php${PHP_VERSION}-phar \
        php${PHP_VERSION}-mbstring \
        php${PHP_VERSION}-openssl \
        php${PHP_VERSION}-curl \
        php${PHP_VERSION}-zip \
        php${PHP_VERSION}-tokenizer \
        mariadb-client \
        su-exec \
        curl

# WP-CLI
RUN curl -o /usr/local/bin/wp https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar && \
    chmod +x /usr/local/bin/wp

# Dedicated user (the www-data group already exists on Alpine)
RUN adduser -S -G www-data www-data

# PHP-FPM: listen on all interfaces, run workers as www-data, log to stderr
RUN sed -i -e 's/^listen = .*/listen = 9000/' \
           -e 's/^user = .*/user = www-data/' \
           -e 's/^group = .*/group = www-data/' \
           /etc/php${PHP_VERSION}/php-fpm.d/www.conf && \
    sed -i -E 's|^;?error_log = .*|error_log = /proc/self/fd/2|' \
           /etc/php${PHP_VERSION}/php-fpm.conf && \
    ln -sf /usr/sbin/php-fpm${PHP_VERSION} /usr/sbin/php-fpm

RUN mkdir -p /var/www/html && chown www-data:www-data /var/www/html

COPY tools/script.sh /usr/local/bin/script.sh
RUN chmod +x /usr/local/bin/script.sh

EXPOSE 9000
ENTRYPOINT ["/usr/local/bin/script.sh"]
