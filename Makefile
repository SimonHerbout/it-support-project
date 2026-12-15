SHELL := /bin/bash
COMPOSE := docker compose

.DEFAULT_GOAL := help

.PHONY: help install-docker setup up down restart ps logs urls test backup restore reset config pull update

help: ## Show this help
	@echo "IT Support Stack"
	@echo
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-10s\033[0m %s\n", $$1, $$2}'

install-docker: ## Install Docker Engine and Compose for your Linux distribution
	./scripts/install-docker.sh

setup: ## Generate .env, pull images and start the stack
	./scripts/setup.sh

up: ## Start the stack (creates .env if needed)
	@test -f .env || ./scripts/setup.sh
	$(COMPOSE) up -d --wait --wait-timeout 480

down: ## Stop the stack, keep all data
	$(COMPOSE) down

restart: ## Restart the stack
	$(COMPOSE) restart

ps: ## Show container and health status
	$(COMPOSE) ps

logs: ## Follow logs of all services (Ctrl+C to stop)
	$(COMPOSE) logs -f --tail=100

urls: ## Show the URLs based on PUBLIC_HOST in .env
	./scripts/urls.sh

test: ## Run the smoke tests
	./scripts/smoke-test.sh

backup: ## Back up databases and persistent volumes
	./scripts/backup.sh

restore: ## Restore a backup: make restore BACKUP=backups/<timestamp>
	@test -n "$(BACKUP)" || (echo "Usage: make restore BACKUP=backups/<timestamp>" && exit 1)
	./scripts/restore.sh "$(BACKUP)"

reset: ## Delete all containers and data (asks for confirmation)
	./scripts/reset.sh

config: ## Validate and print the resolved compose configuration
	$(COMPOSE) config

pull: ## Pull the pinned images
	$(COMPOSE) pull

update: ## Pull newer images for the pinned tags and recreate changed services
	$(COMPOSE) pull
	$(COMPOSE) up -d --wait --wait-timeout 480
