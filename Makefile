# === Project Configuration ===
SHELL      := /bin/bash
.SHELLFLAGS := -o pipefail -c

# Compile variables
CC          = gcc
CFLAGS     ?= -O2 -g
WARNINGS    = -Wall -Wextra
CPPFLAGS   += -Isrc
LDLIBS     += -lm
BUILD_DIR  ?= build
RUN_DIR     = $(BUILD_DIR)/run

# Source files
RDT_SRCS    = $(wildcard src/rdt/*.c)
SRCS        = src/client.c src/server.c $(RDT_SRCS)
HDRS        = $(wildcard src/rdt/*.h)
RDT_OBJS    = $(RDT_SRCS:src/%.c=$(BUILD_DIR)/%.o)
BINS        = $(BUILD_DIR)/server $(BUILD_DIR)/client

# Run arguments
IP         ?= 127.0.0.1
PORT       ?= 8080
FILE       ?= tests/data/sent.txt

# Files of "make format" and "make check-format"
FILES      ?= $(SRCS) $(HDRS)

# === Container Configuration ===
# docker or podman. With a rootless engine, root in the container is the user
# of the host. With a rootful engine, the container needs the id of the user.
ENGINE     ?= $(shell command -v docker >/dev/null 2>&1 && echo docker || echo podman)
IMAGE      ?= localhost/redes
IMAGE_TAG  ?= v1.0
ROOTLESS    = $(shell $(ENGINE) info 2>/dev/null | grep -Eiq '^ *rootless(: true)?$$' && echo yes)
RUN_USER    = $(if $(ROOTLESS),,--user $(shell id -u):$(shell id -g))
RUN_ARGS    = --rm --init $(RUN_USER) -v "$(CURDIR)":/work:z -w /work
# The container has its own build folder: its C library is not the one of the host.
RUN         = $(ENGINE) run $(RUN_ARGS) -e BUILD_DIR=build/container $(IMAGE):$(IMAGE_TAG)

# === Colors ===
GREEN  := \033[32m
BLUE   := \033[34m
YELLOW := \033[33m
RED    := \033[31m
NC     := \033[0m

.DEFAULT_GOAL := help
.DELETE_ON_ERROR:

# Silence most command outputs. "make V=1 ..." shows them.
ifndef V
.SILENT:
endif

##@ General

.PHONY: help
help: ## Display this help message
	@echo -e "$(BLUE)redes Makefile$(NC)"
	@echo ""
	@awk 'BEGIN {FS = ":.*##"; printf "Usage:\n  make $(GREEN)<target>$(NC) [VARIABLE=value]\n"} /^[a-zA-Z_0-9\/%-]+:.*?##/ { printf "  $(GREEN)%-18s$(NC) %s\n", $$1, $$2 } /^##@/ { printf "\n$(BLUE)%s$(NC)\n", substr($$0, 5) } ' $(MAKEFILE_LIST)
	@echo ""

##@ Build and Run

.PHONY: build
build: $(BINS) ## Build the server and the client in build/
	@echo -e "$(GREEN)>> Build complete: $(BINS)$(NC)"

$(BINS): $(BUILD_DIR)/%: $(BUILD_DIR)/%.o $(RDT_OBJS)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $^ $(LDLIBS)

$(BUILD_DIR)/%.o: src/%.c $(HDRS) Makefile
	mkdir -p $(@D)
	$(CC) $(CPPFLAGS) $(WARNINGS) $(CFLAGS) -c -o $@ $<

.PHONY: run-server
run-server: $(BUILD_DIR)/server ## Run the server: PORT (stop it with Ctrl+C)
	mkdir -p $(RUN_DIR)
	rm -f $(RUN_DIR)/received.txt
	@echo -e "$(BLUE)>> Server on port $(PORT). Output: $(RUN_DIR)/received.txt, $(RUN_DIR)/server.log$(NC)"
	cd $(RUN_DIR) && "$(CURDIR)/$(BUILD_DIR)/server" $(PORT) > server.log

.PHONY: run-client
run-client: $(BUILD_DIR)/client ## Send a file: IP, PORT, FILE
	mkdir -p $(RUN_DIR)
	cp -- "$(FILE)" $(RUN_DIR)/sent.txt
	@echo -e "$(BLUE)>> Sending $(FILE) to $(IP):$(PORT). Log: $(RUN_DIR)/client.log$(NC)"
	cd $(RUN_DIR) && "$(CURDIR)/$(BUILD_DIR)/client" $(IP) $(PORT) > client.log
	@echo -e "$(GREEN)>> Client finished. Compare the files with: make check-transfer$(NC)"

.PHONY: check-transfer
check-transfer: ## Compare the hashes of the sent and the received file
	cd $(RUN_DIR) && sha1sum sent.txt received.txt
	cmp $(RUN_DIR)/sent.txt $(RUN_DIR)/received.txt || (echo -e "$(RED)Error: the files are different$(NC)"; exit 1)
	@echo -e "$(GREEN)>> The files are equal.$(NC)"

##@ Code Checks

.PHONY: lint
lint: ## Report the findings of clang-tidy (changes no file)
	command -v clang-tidy >/dev/null || (echo -e "$(RED)Error: clang-tidy not found. Use 'make docker-lint'$(NC)"; exit 1)
	@echo -e "$(BLUE)>> Linting...$(NC)"
	clang-tidy --quiet $(SRCS) -- $(CPPFLAGS) $(WARNINGS) || (echo -e "$(RED)Error: lint failed$(NC)"; exit 1)
	@echo -e "$(GREEN)>> Linting complete.$(NC)"

.PHONY: format
format: ## Format the C files in place: FILES
	command -v clang-format >/dev/null || (echo -e "$(RED)Error: clang-format not found. Use 'make docker-format'$(NC)"; exit 1)
	clang-format -i $(FILES)
	@echo -e "$(GREEN)>> Formatting complete.$(NC)"

.PHONY: check-format
check-format: ## Report the C files that "format" would change: FILES
	command -v clang-format >/dev/null || (echo -e "$(RED)Error: clang-format not found. Use 'make docker-check-format'$(NC)"; exit 1)
	clang-format --dry-run --Werror $(FILES)
	@echo -e "$(GREEN)>> Formatting check passed.$(NC)"

##@ Container (docker or podman: ENGINE)

.PHONY: docker-image
docker-image: ## Build the image of ci/Dockerfile
	@echo -e "$(BLUE)>> Building $(IMAGE):$(IMAGE_TAG) with $(ENGINE)...$(NC)"
	$(ENGINE) build -f ci/Dockerfile -t $(IMAGE):$(IMAGE_TAG) ci

.PHONY: docker-shell
docker-shell: ## Open a shell in the container
	$(ENGINE) run -it $(RUN_ARGS) $(IMAGE):$(IMAGE_TAG) bash

.PHONY: docker-build
docker-build: ## Run "make build" in the container
	$(RUN) make build

.PHONY: docker-lint
docker-lint: ## Run "make lint" in the container
	$(RUN) make lint

.PHONY: docker-format
docker-format: ## Run "make format" in the container
	$(RUN) make format FILES="$(FILES)"

.PHONY: docker-check-format
docker-check-format: ## Run "make check-format" in the container
	$(RUN) make check-format FILES="$(FILES)"

##@ Clean

.PHONY: clean
clean: ## Remove build/
	rm -rf $(BUILD_DIR)
	@echo -e "$(GREEN)>> Clean complete.$(NC)"
