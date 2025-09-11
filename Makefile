# ===================================
# Docker Multi-Environment Makefile
# Production-Ready DevOps Automation
# ===================================

# Colors for output
RED := \033[0;31m
GREEN := \033[0;32m
YELLOW := \033[1;33m
BLUE := \033[0;34m
NC := \033[0m # No Color

# Project configuration
PROJECT_NAME := docker-multi-env
COMPOSE_PROJECT_NAME := myproject
ENV_FILE := .env
COMPOSE_FILE := docker-compose.yml
DEV_COMPOSE_FILE := docker-compose.dev.yml
PROD_COMPOSE_FILE := docker-compose.prod.yml

# Default environment
ENV := development

# Help target
.PHONY: help
help: ## Show this help message
	@echo -e "$(BLUE)Docker Multi-Environment Management$(NC)"
	@echo ""
	@echo -e "$(GREEN)Available targets:$(NC)"
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?## / {printf "  $(YELLOW)%-20s$(NC) %s\n", $$1, $$2}' $(MAKEFILE_LIST)

# ===================================
# Environment Management
# ===================================

.PHONY: env-dev env-prod env-check
env-dev: ## Set development environment
	@echo -e "$(BLUE)Setting up development environment...$(NC)"
	@cp .env.development .env
	@echo -e "$(GREEN)Development environment configured$(NC)"

env-prod: ## Set production environment
	@echo -e "$(BLUE)Setting up production environment...$(NC)"
	@cp .env.production .env
	@echo -e "$(GREEN)Production environment configured$(NC)"

env-check: ## Check current environment configuration
	@echo -e "$(BLUE)Current environment configuration:$(NC)"
	@if [ -f .env ]; then \
		echo -e "$(GREEN)Environment file exists$(NC)"; \
		grep -E "^(NODE_ENV|BUILD_TARGET|COMPOSE_PROJECT_NAME)" .env || true; \
	else \
		echo -e "$(RED)No environment file found$(NC)"; \
		echo "Run 'make env-dev' or 'make env-prod' first"; \
	fi

# ===================================
# Development Environment
# ===================================

.PHONY: dev dev-build dev-up dev-down dev-logs dev-shell
dev: env-dev dev-up ## Start development environment
	@echo -e "$(GREEN)Development environment started$(NC)"
	@make dev-status

dev-build: env-dev ## Build development environment
	@echo -e "$(BLUE)Building development environment...$(NC)"
	docker-compose -f $(COMPOSE_FILE) -f $(DEV_COMPOSE_FILE) build
	@echo -e "$(GREEN)Development build completed$(NC)"

dev-up: env-dev ## Start development services
	@echo -e "$(BLUE)Starting development services...$(NC)"
	docker-compose -f $(COMPOSE_FILE) -f $(DEV_COMPOSE_FILE) up -d
	@echo -e "$(GREEN)Development services started$(NC)"

dev-down: ## Stop development services
	@echo -e "$(BLUE)Stopping development services...$(NC)"
	docker-compose -f $(COMPOSE_FILE) -f $(DEV_COMPOSE_FILE) down
	@echo -e "$(GREEN)Development services stopped$(NC)"

dev-logs: ## Show development logs
	docker-compose -f $(COMPOSE_FILE) -f $(DEV_COMPOSE_FILE) logs -f

dev-shell: ## Access development container shell
	@echo "Available containers:"
	@docker-compose -f $(COMPOSE_FILE) -f $(DEV_COMPOSE_FILE) ps --services
	@read -p "Enter container name: " container; \
	docker-compose -f $(COMPOSE_FILE) -f $(DEV_COMPOSE_FILE) exec $$container bash

# ===================================
# Production Environment
# ===================================

.PHONY: prod prod-build prod-up prod-down prod-logs prod-deploy
prod: env-prod prod-up ## Start production environment
	@echo -e "$(GREEN)Production environment started$(NC)"
	@make prod-status

prod-build: env-prod ## Build production environment
	@echo -e "$(BLUE)Building production environment...$(NC)"
	docker-compose -f $(COMPOSE_FILE) -f $(PROD_COMPOSE_FILE) build
	@echo -e "$(GREEN)Production build completed$(NC)"

prod-up: env-prod ## Start production services
	@echo -e "$(BLUE)Starting production services...$(NC)"
	docker-compose -f $(COMPOSE_FILE) -f $(PROD_COMPOSE_FILE) up -d
	@echo -e "$(GREEN)Production services started$(NC)"

prod-down: ## Stop production services
	@echo -e "$(BLUE)Stopping production services...$(NC)"
	docker-compose -f $(COMPOSE_FILE) -f $(PROD_COMPOSE_FILE) down
	@echo -e "$(GREEN)Production services stopped$(NC)"

prod-logs: ## Show production logs
	docker-compose -f $(COMPOSE_FILE) -f $(PROD_COMPOSE_FILE) logs -f --tail=50

prod-deploy: env-prod ## Deploy to production with SSL and monitoring
	@echo -e "$(BLUE)Deploying to production...$(NC)"
	docker-compose -f $(COMPOSE_FILE) -f $(PROD_COMPOSE_FILE) --profile ssl --profile monitoring --profile watchtower up -d
	@echo -e "$(GREEN)Production deployment completed$(NC)"

# ===================================
# Service Management
# ===================================

.PHONY: status ps restart health logs
status: ## Show service status
	@echo -e "$(BLUE)Service Status:$(NC)"
	@if [ -f .env ]; then \
		if grep -q "NODE_ENV=development" .env; then \
			docker-compose -f $(COMPOSE_FILE) -f $(DEV_COMPOSE_FILE) ps; \
		else \
			docker-compose -f $(COMPOSE_FILE) -f $(PROD_COMPOSE_FILE) ps; \
		fi \
	else \
		echo -e "$(RED)No environment configured$(NC)"; \
	fi

ps: status ## Alias for status

restart: ## Restart specific service
	@read -p "Enter service name to restart: " service; \
	if [ -f .env ]; then \
		if grep -q "NODE_ENV=development" .env; then \
			docker-compose -f $(COMPOSE_FILE) -f $(DEV_COMPOSE_FILE) restart $$service; \
		else \
			docker-compose -f $(COMPOSE_FILE) -f $(PROD_COMPOSE_FILE) restart $$service; \
		fi \
	fi

health: ## Run comprehensive health checks
	@echo -e "$(BLUE)Running health checks...$(NC)"
	@if [ -x .scripts/health-check.sh ]; then \
		./.scripts/health-check.sh; \
	else \
		echo -e "$(RED)Health check script not found$(NC)"; \
	fi

logs: ## Show logs for specific service
	@read -p "Enter service name for logs: " service; \
	if [ -f .env ]; then \
		if grep -q "NODE_ENV=development" .env; then \
			docker-compose -f $(COMPOSE_FILE) -f $(DEV_COMPOSE_FILE) logs -f $$service; \
		else \
			docker-compose -f $(COMPOSE_FILE) -f $(PROD_COMPOSE_FILE) logs -f $$service; \
		fi \
	fi

# ===================================
# Database Management
# ===================================

.PHONY: db-backup db-restore db-shell db-reset
db-backup: ## Backup database
	@echo -e "$(BLUE)Starting database backup...$(NC)"
	@if [ -x .scripts/backup.sh ]; then \
		./.scripts/backup.sh --databases-only; \
	else \
		echo -e "$(RED)Backup script not found$(NC)"; \
	fi

db-restore: ## Restore database from backup
	@echo -e "$(BLUE)Database restore...$(NC)"
	@read -p "Enter backup file path: " backup_file; \
	if [ -x .scripts/restore.sh ]; then \
		./.scripts/restore.sh $$backup_file; \
	else \
		echo -e "$(RED)Restore script not found$(NC)"; \
	fi

db-shell: ## Access database shell
	@echo -e "$(BLUE)Opening database shell...$(NC)"
	@if docker ps --format "{{.Names}}" | grep -q "mariadb_server"; then \
		docker exec -it mariadb_server mysql -u root -p; \
	else \
		echo -e "$(RED)MariaDB container not running$(NC)"; \
	fi

db-reset: ## Reset database (WARNING: Destructive)
	@echo -e "$(RED)WARNING: This will destroy all data!$(NC)"
	@read -p "Are you sure? (y/N): " confirm; \
	if [ "$$confirm" = "y" ] || [ "$$confirm" = "Y" ]; then \
		docker-compose down -v; \
		docker volume prune -f; \
		echo -e "$(GREEN)Database reset completed$(NC)"; \
	else \
		echo -e "$(YELLOW)Operation cancelled$(NC)"; \
	fi

# ===================================
# SSL Certificate Management
# ===================================

.PHONY: ssl-init ssl-renew ssl-status
ssl-init: ## Initialize SSL certificates
	@echo -e "$(BLUE)Initializing SSL certificates...$(NC)"
	@if [ -x .scripts/ssl-setup.sh ]; then \
		./.scripts/ssl-setup.sh; \
	else \
		echo -e "$(RED)SSL setup script not found$(NC)"; \
	fi

ssl-renew: ## Renew SSL certificates
	@echo -e "$(BLUE)Renewing SSL certificates...$(NC)"
	docker-compose exec certbot certbot renew --webroot --webroot-path=/var/www/certbot

ssl-status: ## Check SSL certificate status
	@echo -e "$(BLUE)SSL Certificate Status:$(NC)"
	@if docker ps --format "{{.Names}}" | grep -q "certbot_ssl"; then \
		docker-compose exec certbot certbot certificates; \
	else \
		echo -e "$(RED)Certbot container not running$(NC)"; \
	fi

# ===================================
# Monitoring and Observability
# ===================================

.PHONY: monitoring-up monitoring-down metrics grafana prometheus
monitoring-up: ## Start monitoring services
	@echo -e "$(BLUE)Starting monitoring services...$(NC)"
	docker-compose --profile monitoring up -d
	@echo -e "$(GREEN)Monitoring services started$(NC)"
	@echo -e "Prometheus: http://localhost:9090"
	@echo -e "Grafana: http://localhost:3000"

monitoring-down: ## Stop monitoring services
	@echo -e "$(BLUE)Stopping monitoring services...$(NC)"
	docker-compose --profile monitoring down

metrics: ## Show system metrics
	@echo -e "$(BLUE)System Metrics:$(NC)"
	@docker stats --no-stream

grafana: ## Open Grafana dashboard
	@echo -e "$(BLUE)Opening Grafana...$(NC)"
	@if command -v open >/dev/null 2>&1; then \
		open http://localhost:3000; \
	else \
		echo "Grafana available at: http://localhost:3000"; \
	fi

prometheus: ## Open Prometheus dashboard
	@echo -e "$(BLUE)Opening Prometheus...$(NC)"
	@if command -v open >/dev/null 2>&1; then \
		open http://localhost:9090; \
	else \
		echo "Prometheus available at: http://localhost:9090"; \
	fi

# ===================================
# Maintenance and Cleanup
# ===================================

.PHONY: clean clean-all clean-images clean-volumes update
clean: ## Clean up stopped containers and unused networks
	@echo -e "$(BLUE)Cleaning up...$(NC)"
	docker container prune -f
	docker network prune -f
	@echo -e "$(GREEN)Cleanup completed$(NC)"

clean-all: ## Clean everything (containers, networks, images, volumes)
	@echo -e "$(RED)WARNING: This will remove all Docker resources!$(NC)"
	@read -p "Are you sure? (y/N): " confirm; \
	if [ "$$confirm" = "y" ] || [ "$$confirm" = "Y" ]; then \
		docker system prune -af; \
		docker volume prune -f; \
		echo -e "$(GREEN)Full cleanup completed$(NC)"; \
	else \
		echo -e "$(YELLOW)Operation cancelled$(NC)"; \
	fi

clean-images: ## Remove unused Docker images
	@echo -e "$(BLUE)Cleaning unused images...$(NC)"
	docker image prune -af
	@echo -e "$(GREEN)Image cleanup completed$(NC)"

clean-volumes: ## Remove unused Docker volumes
	@echo -e "$(RED)WARNING: This may remove persistent data!$(NC)"
	@read -p "Are you sure? (y/N): " confirm; \
	if [ "$$confirm" = "y" ] || [ "$$confirm" = "Y" ]; then \
		docker volume prune -f; \
		echo -e "$(GREEN)Volume cleanup completed$(NC)"; \
	else \
		echo -e "$(YELLOW)Operation cancelled$(NC)"; \
	fi

update: ## Update Docker images
	@echo -e "$(BLUE)Updating Docker images...$(NC)"
	@if [ -f .env ]; then \
		if grep -q "NODE_ENV=development" .env; then \
			docker-compose -f $(COMPOSE_FILE) -f $(DEV_COMPOSE_FILE) pull; \
		else \
			docker-compose -f $(COMPOSE_FILE) -f $(PROD_COMPOSE_FILE) pull; \
		fi \
	fi
	@echo -e "$(GREEN)Images updated$(NC)"

# ===================================
# Development Tools
# ===================================

.PHONY: dev-urls install-deps lint test
dev-urls: ## Show development URLs
	@echo -e "$(BLUE)Development URLs:$(NC)"
	@echo -e "Main Site: http://localhost:8080"
	@echo -e "PHP-FPM: http://localhost:9000"
	@echo -e "Python Apps: http://localhost:8000"
	@echo -e "Nuxt App: http://localhost:3000"
	@echo -e "Next.js App: http://localhost:3001"
	@echo -e "phpMyAdmin: http://localhost:8083"
	@echo -e "Adminer: http://localhost:8082"
	@echo -e "Redis Commander: http://localhost:8081"
	@echo -e "MailHog: http://localhost:8025"

install-deps: ## Install development dependencies
	@echo -e "$(BLUE)Installing dependencies...$(NC)"
	@chmod +x .scripts/*.sh
	@echo -e "$(GREEN)Dependencies installed$(NC)"

lint: ## Run code linting
	@echo -e "$(BLUE)Running linting...$(NC)"
	@if command -v shellcheck >/dev/null 2>&1; then \
		find .scripts -name "*.sh" -exec shellcheck {} \;; \
		echo -e "$(GREEN)Linting completed$(NC)"; \
	else \
		echo -e "$(YELLOW)shellcheck not found, skipping lint$(NC)"; \
	fi

test: ## Run tests
	@echo -e "$(BLUE)Running tests...$(NC)"
	@make health
	@echo -e "$(GREEN)Tests completed$(NC)"

# ===================================
# Default target
# ===================================

.DEFAULT_GOAL := help

# Development shortcuts
.PHONY: dev-status prod-status
dev-status: ## Show development environment status
	@echo -e "$(BLUE)Development Environment Status:$(NC)"
	@docker-compose -f $(COMPOSE_FILE) -f $(DEV_COMPOSE_FILE) ps

prod-status: ## Show production environment status
	@echo -e "$(BLUE)Production Environment Status:$(NC)"
	@docker-compose -f $(COMPOSE_FILE) -f $(PROD_COMPOSE_FILE) ps