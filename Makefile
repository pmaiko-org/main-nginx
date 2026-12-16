COMPOSE_BASE = docker-compose.yaml
NETWORK_NAME = shared_network
.PHONY: build down rebuild logs ps reload check-config check-telemetry \
	create-network remove-network list-networks

build: create-network check-telemetry
	$(MAKE) down
	docker compose --env-file .env -f $(COMPOSE_BASE) up --build -d --remove-orphans

down:
	docker compose --env-file .env -f $(COMPOSE_BASE) down --remove-orphans

rebuild:
	docker compose --env-file .env -f $(COMPOSE_BASE) build --no-cache

logs:
	docker compose --env-file .env -f $(COMPOSE_BASE) logs -f

ps:
	docker compose --env-file .env -f $(COMPOSE_BASE) ps

check-config:
	docker compose --env-file .env -f $(COMPOSE_BASE) exec -T nginx nginx -t

check-telemetry:
	docker compose --env-file .env -f $(COMPOSE_BASE) run --rm --no-deps telemetry validate --config=/etc/otelcol/config.yaml

reload: check-config
	docker compose --env-file .env -f $(COMPOSE_BASE) exec -T nginx nginx -s reload

create-network:
	@docker network inspect $(NETWORK_NAME) > /dev/null 2>&1 || \
	docker network create $(NETWORK_NAME)
	@echo "Network '$(NETWORK_NAME)' is ready"

remove-network:
	@docker network rm $(NETWORK_NAME) 2>/dev/null || \
	echo "Network '$(NETWORK_NAME)' does not exist"
	@echo "Network '$(NETWORK_NAME)' removed"

list-networks:
	@docker network ls
