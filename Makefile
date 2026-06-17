DOCKER_IMAGE := cdc_extreme
DOCKER_RUN   := docker run --rm -v "$(PWD)":/workspace -w /workspace $(DOCKER_IMAGE)

.PHONY: all docker-build docker-run sim-01 sim-02 clean help

help:
	@echo "Targets:"
	@echo "  docker-build  Build the simulation Docker image"
	@echo "  docker-run    Drop into an interactive shell inside the container"
	@echo "  sim-01        Run CDC #1 — 2-FF Synchronizer simulation"
	@echo "  sim-02        Run CDC #2 — Pausible Clocking simulation"
	@echo "  all           Run all simulations"
	@echo "  clean         Remove all simulation outputs"

all: sim-01 sim-02

docker-build:
	docker build -t $(DOCKER_IMAGE) .

docker-run: docker-build
	docker run -it --rm -v "$(PWD)":/workspace -w /workspace $(DOCKER_IMAGE) bash

sim-01:
	bash 01_two_ff_synchronizer/run.sh

sim-02:
	bash 02_pausible_clocking/run.sh

clean: docker-build
	$(DOCKER_RUN) make -C 01_two_ff_synchronizer/sim clean
	$(DOCKER_RUN) make -C 02_pausible_clocking/sim clean
