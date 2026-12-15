VERSION ?= 6.27.0
CUDA_PLUGIN_VERSION ?= 6.22.1
CUDA_VERSION ?= 11.5
REL ?= $(VERSION)-local
THREADS ?= $(shell nproc)
PRIORITY ?= 0
REPO ?= ghcr.io/metal3d/xmrig
CC ?= podman

BUILD_ARGS = --build-arg XMRIG_VERSION=$(VERSION) \
	--build-arg CUDA_PLUGIN_VERSION=$(CUDA_PLUGIN_VERSION) \
	--build-arg CUDA_VERSION=$(CUDA_VERSION)

.PHONY: all build run run-cuda lint changelog

all: build run

build:
	$(CC) build -t $(REPO):$(REL) $(BUILD_ARGS) .
	$(CC) tag $(REPO):$(REL) $(REPO):latest

run: build
	$(CC) run --rm -it -e THREADS=$(THREADS) -e PRIORITY=$(PRIORITY) $(REPO):$(REL)

run-cuda: build
	$(CC) run \
		--device nvidia.com/gpu=all \
		--device /dev/cpu \
		--device /dev/cpu_dma_latency \
		--security-opt=label=disable \
		--rm -it \
		--cap-add=ALL \
		--privileged \
		-e THREADS=$(THREADS) \
		-e PRIORITY=$(PRIORITY) \
		-e CUDA=true \
		-e NO_CPU=true \
		$(REPO):$(REL)

lint:
	shellcheck entrypoint.sh

changelog:
	git cliff --output CHANGELOG.md
