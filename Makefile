SHELL := /bin/sh

# Allow overriding compose and project name
COMPOSE ?= docker compose
COMPOSE_FILE ?= compose.yaml
COMPOSE_ENV ?= .env
PROJECT_NAME ?= n8n-compose

export COMPOSE_PROJECT_NAME := $(PROJECT_NAME)

.PHONY: up down restart logs ps pull update backup restore check-stopped shell copy

up:
	$(COMPOSE) -f $(COMPOSE_FILE) --env-file $(COMPOSE_ENV) up -d

down:
	$(COMPOSE) -f $(COMPOSE_FILE) --env-file $(COMPOSE_ENV) down

restart:
	$(COMPOSE) -f $(COMPOSE_FILE) --env-file $(COMPOSE_ENV) up -d --force-recreate

logs:
	$(COMPOSE) -f $(COMPOSE_FILE) --env-file $(COMPOSE_ENV) logs -f --tail=200

ps:
	$(COMPOSE) -f $(COMPOSE_FILE) --env-file $(COMPOSE_ENV) ps

pull:
	$(COMPOSE) -f $(COMPOSE_FILE) --env-file $(COMPOSE_ENV) pull

update: pull up

# Backup/restore the named data volume
VOLUME_NAME := $(COMPOSE_PROJECT_NAME)_n8n_data
BACKUP_FILE ?= n8n_data_$(shell date +%Y-%m-%d_%H%M%S).tar.gz

# Copying the database while n8n writes to it can give a broken backup, and
# restoring under a running n8n corrupts it, so both want n8n stopped.
check-stopped:
	@if [ -n "$$($(COMPOSE) -f $(COMPOSE_FILE) --env-file $(COMPOSE_ENV) ps -q --status running n8n)" ]; then \
		echo "n8n is running. Stop it with 'make down' first."; exit 1; \
	fi

# The archive holds the encryption key next to the saved credentials, so only
# the current user may read it.
backup: check-stopped
	@umask 077 && docker run --rm -v $(VOLUME_NAME):/data:ro busybox tar czf - -C /data . > "$(BACKUP_FILE).part" \
		&& mv "$(BACKUP_FILE).part" "$(BACKUP_FILE)" \
		|| { echo "Backup failed. $(BACKUP_FILE).part is incomplete."; exit 1; }
	@echo "Backup written to $(BACKUP_FILE)"
	@echo "It holds your n8n encryption key and credentials: keep it private."

# The archive is read in full before the current data is removed
restore: check-stopped
	@if [ -z "$(FILE)" ]; then echo "Usage: make restore FILE=path/to/backup.tar.gz"; exit 1; fi
	@if ! tar tzf "$(FILE)" >/dev/null 2>&1; then \
		echo "$(FILE) is missing or is not a complete backup. Nothing was changed."; exit 1; \
	fi
	docker run --rm -i -v $(VOLUME_NAME):/data busybox \
		sh -c "find /data -mindepth 1 -delete && tar xzf - -C /data" < "$(FILE)"
	@echo "Restore completed from $(FILE)"

# Open an interactive shell inside the n8n container
shell:
	$(COMPOSE) -f $(COMPOSE_FILE) --env-file $(COMPOSE_ENV) exec n8n bash || \
	$(COMPOSE) -f $(COMPOSE_FILE) --env-file $(COMPOSE_ENV) exec n8n sh

# Copy files from host to the running n8n container
# Usage: make copy SRC=./local-files/my.json DEST=/files/
copy:
	@if [ -z "$(SRC)" ] || [ -z "$(DEST)" ]; then \
		echo "Usage: make copy SRC=/path/on/host DEST=/path/in/container"; exit 1; \
	fi
	@CID=$$($(COMPOSE) -f $(COMPOSE_FILE) --env-file $(COMPOSE_ENV) ps -q n8n); \
	if [ -z "$$CID" ]; then \
		echo "n8n container not running. Start it with 'make up' first."; exit 1; \
	fi; \
	docker cp $(SRC) $$CID:$(DEST)
