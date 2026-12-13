FROM alpine:3.24
RUN apk --no-cache add mariadb mariadb-client
RUN mkdir -p /run/mysqld && \
	chown mysql:mysql /run/mysqld
COPY conf/mariadb-server.cnf /etc/my.cnf.d/mariadb-server.cnf
COPY tools/script.sh /usr/local/bin/script.sh
RUN chmod +x /usr/local/bin/script.sh
ENTRYPOINT ["/usr/local/bin/script.sh"]
