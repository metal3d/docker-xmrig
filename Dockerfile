# syntax=docker/dockerfile:1

FROM ubuntu:22.04 AS build-cuda-plugin
LABEL maintainer="Patrice Ferlet <metal3d@gmail.com>"

ENV DEBIAN_FRONTEND=noninteractive

ARG CUDA_PLUGIN_VERSION="6.22.1"
ARG CUDA_VERSION="11.5"

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential \
        ca-certificates \
        cmake \
        curl \
        nvidia-cuda-toolkit \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /xmrig-cuda
RUN curl -fsSL "https://github.com/xmrig/xmrig-cuda/archive/refs/tags/v${CUDA_PLUGIN_VERSION}.tar.gz" \
    | tar -xz --strip-components=1

RUN cmake -S . -B build \
        -DCUDA_LIB=/usr/lib/x86_64-linux-gnu/stubs/libcuda.so \
        -DCUDA_TOOLKIT_ROOT_DIR=/usr/lib/x86_64-linux-gnu \
        -DCUDA_VERSION="${CUDA_VERSION}" \
    && cmake --build build -j "$(nproc)"


FROM ubuntu:22.04 AS build-runner
LABEL maintainer="Patrice Ferlet <metal3d@gmail.com>"

ENV DEBIAN_FRONTEND=noninteractive

ARG XMRIG_VERSION="6.27.0"

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        autoconf \
        automake \
        build-essential \
        ca-certificates \
        cmake \
        curl \
        libtool \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /xmrig
RUN curl -fsSL "https://github.com/xmrig/xmrig/archive/refs/tags/v${XMRIG_VERSION}.tar.gz" \
    | tar -xz --strip-components=1

WORKDIR /xmrig/scripts
RUN ./build_deps.sh

WORKDIR /xmrig/build
RUN cmake .. -DXMRIG_DEPS=scripts/deps \
    && cmake --build . -j "$(nproc)"


FROM ubuntu:22.04 AS runner
LABEL maintainer="Patrice Ferlet <metal3d@gmail.com>"
LABEL org.opencontainers.image.source="https://github.com/metal3d/docker-xmrig"
LABEL org.opencontainers.image.description="XMRig miner with CUDA support on Docker, Podman, Kubernetes..."
LABEL org.opencontainers.image.licenses="MIT"

ARG XMRIG_VERSION="6.27.0"
LABEL org.opencontainers.image.version="${XMRIG_VERSION}"

ENV DEBIAN_FRONTEND=noninteractive

# NVIDIA driver libraries are intentionally NOT installed here: the NVIDIA
# Container Toolkit / CDI injects them from the host. Bundling them causes
# "file exists" mount errors with recent versions of the toolkit.
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        libnvrtc11.2 \
        ocl-icd-libopencl1 \
    && ln -sf /usr/lib/x86_64-linux-gnu/libOpenCL.so.1 /usr/lib/x86_64-linux-gnu/libOpenCL.so \
    && rm -rf /var/lib/apt/lists/*

COPY --from=build-runner /xmrig/build/xmrig /xmrig/xmrig
COPY --from=build-runner /xmrig/src/config.json /xmrig/config.json
COPY --from=build-cuda-plugin /xmrig-cuda/build/libxmrig-cuda.so /xmrig/libxmrig-cuda.so

ENV POOL_USER="44vjAVKLTFc7jxTv5ij1ifCv2YCFe3bpTgcRyR6uKg84iyFhrCesstmWNUppRCrxCsMorTP8QKxMrD3QfgQ41zsqMgPaXY5" \
    POOL_PASS="" \
    POOL_URL="xmr.k8s.metal3d.org:8080" \
    DONATE_LEVEL=5 \
    PRIORITY=0 \
    THREADS=0 \
    THREAD_DIVISOR="2" \
    ACCESS_TOKEN="" \
    WORKERNAME="" \
    NICEHASH="true" \
    HTTP_HOST="0.0.0.0" \
    HTTP_PORT="3000" \
    PATH="/xmrig:${PATH}" \
    CUDA=false \
    CUDA_LOADER="/xmrig/libxmrig-cuda.so" \
    CUDA_BF="" \
    OPENCL=false \
    NO_CPU=false \
    ALGO="" \
    COIN=""

WORKDIR /xmrig
COPY entrypoint.sh /entrypoint.sh
EXPOSE 3000
ENTRYPOINT ["/entrypoint.sh"]
CMD ["xmrig"]
