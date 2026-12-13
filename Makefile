COMPOSE  = docker compose -f srcs/docker-compose.yml
DATA_DIR = /home/lurossi/data
SECRETS  = db_password db_root_password wp_admin_password wp_user_password

all: up

# Stop with a clear message if configuration files are missing
check:
	@test -f srcs/.env || { echo "Missing srcs/.env (see DEV_DOC.md)"; exit 1; }
	@for s in $(SECRETS); do \
		test -f secrets/$$s.txt || { echo "Missing secrets/$$s.txt (see DEV_DOC.md)"; exit 1; }; \
	done

# Host folders used by the named volumes
dirs:
	@mkdir -p $(DATA_DIR)/mariadb $(DATA_DIR)/wordpress

up: check dirs
	$(COMPOSE) up --build -d

down:
	$(COMPOSE) down

stop:
	$(COMPOSE) stop

start:
	$(COMPOSE) start

ps:
	$(COMPOSE) ps

logs:
	$(COMPOSE) logs -f

# Remove containers and network (data is kept)
clean: down

# Remove everything: containers, network, images, volumes and data
fclean:
	$(COMPOSE) down -v --rmi all
	sudo rm -rf $(DATA_DIR)

re: fclean all

.PHONY: all check dirs up down stop start ps logs clean fclean re
