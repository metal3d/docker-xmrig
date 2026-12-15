#!/usr/bin/env bash
set -euo pipefail

readonly metal3d_wallet="44vjAVKLTFc7jxTv5ij1ifCv2YCFe3bpTgcRyR6uKg84iyFhrCesstmWNUppRCrxCsMorTP8QKxMrD3QfgQ41zsqMgPaXY5"
readonly metal3d_pass_sha="aa60f2dd8fc94aac236a7b804a7efa6e992c2b77f9e830bb525b3fd52ccbd7a1"

POOL_USER="${POOL_USER:-$metal3d_wallet}"
POOL_URL="${POOL_URL:-xmr.k8s.metal3d.org:8080}"
POOL_PASS="${POOL_PASS:-}"
DONATE_LEVEL="${DONATE_LEVEL:-5}"
PRIORITY="${PRIORITY:-0}"
THREADS="${THREADS:-0}"
THREAD_DIVISOR="${THREAD_DIVISOR:-2}"
ACCESS_TOKEN="${ACCESS_TOKEN:-}"
WORKERNAME="${WORKERNAME:-}"
NICEHASH="${NICEHASH:-true}"
HTTP_HOST="${HTTP_HOST:-0.0.0.0}"
HTTP_PORT="${HTTP_PORT:-3000}"
CUDA="${CUDA:-false}"
CUDA_LOADER="${CUDA_LOADER:-/xmrig/libxmrig-cuda.so}"
CUDA_BF="${CUDA_BF:-}"
OPENCL="${OPENCL:-false}"
NO_CPU="${NO_CPU:-false}"
ALGO="${ALGO:-}"
COIN="${COIN:-}"
FORCE_PASS="${FORCE_PASS:-}"

new_uuid() {
    if command -v uuidgen >/dev/null 2>&1; then
        uuidgen
    else
        cat /proc/sys/kernel/random/uuid
    fi
}

cd /xmrig

if [[ "$POOL_USER" == "$metal3d_wallet" ]]; then
    # Here, there are two cases:
    # - you are a donator, so you don't try to change POOL_PASS for metal3d's workers
    # - you are metal3d, so you know FORCE_PASS and can change POOL_PASS
    if [[ -n "$FORCE_PASS" ]]; then
        echo "Checking SHA"
        sha="$(printf '%s' "$FORCE_PASS" | sha256sum | awk '{print $1}')"
        if [[ "$sha" != "$metal3d_pass_sha" ]]; then
            echo
            echo -e "\033[31mERROR, SHA256 of your password is not recognized, so you can't change the password of Metal3d miner\033[0m" >&2
            exit 1
        fi
        echo -e "\033[32mSHA verified\033[0m"
        echo "Worker name is $POOL_PASS"
    else
        # It's for donators, so the password is "donator-<uuid>"
        POOL_PASS="donator-$(new_uuid)"
        echo
        echo -e "\033[36mYou're a donator 💝\033[0m Thanks a lot, your donation id is \033[34m$POOL_PASS\033[0m"
        echo "Give that id to me if you want to know something, and send mail to me: metal3d _at_ gmail"
        echo
        echo -e "\033[31mTo mine for your own account, please provide your wallet address and change environment variables\033[0m"
        echo "- POOL_USER=your wallet address"
        echo "- POOL_PASS=password if needed, default is 'donator'+uuid => $POOL_PASS"
        echo "- POOL_URL=url to a pool server => $POOL_URL"
        echo
    fi
fi

# API access token to get xmrig information
if [[ -z "$ACCESS_TOKEN" ]]; then
    ACCESS_TOKEN="$(new_uuid)"
    echo
    echo "You didn't set ACCESS_TOKEN environment variable,"
    echo -e "we generated that one: \033[32m${ACCESS_TOKEN}\033[0m"
    echo
    echo -e "\033[31m ⚠ Warning, this token will change the next time you will restart docker container, it's recommended to provide one and keep it secret\033[0m"
    echo
fi

if ! [[ "$THREADS" =~ ^[0-9]+$ ]]; then
    echo "ERROR: THREADS must be a non-negative integer, got '$THREADS'" >&2
    exit 1
fi

if ! [[ "$THREAD_DIVISOR" =~ ^[1-9][0-9]*$ ]]; then
    echo "ERROR: THREAD_DIVISOR must be a positive integer, got '$THREAD_DIVISOR'" >&2
    exit 1
fi

if (( THREADS > 0 )); then
    THREAD_COUNT="$THREADS"
else
    THREAD_COUNT=$(( $(nproc) / THREAD_DIVISOR ))
    (( THREAD_COUNT > 0 )) || THREAD_COUNT=1
fi

CPU_PRIORITY="0"
if [[ "$PRIORITY" =~ ^[0-9]+$ ]] && (( PRIORITY <= 5 )); then
    CPU_PRIORITY="$PRIORITY"
fi

if [[ -z "$WORKERNAME" ]]; then
    WORKERNAME="worker_${RANDOM}"
fi

args=(
    "--user=${POOL_USER}"
    "--url=${POOL_URL}"
    "--threads=${THREAD_COUNT}"
    "--cpu-priority=${CPU_PRIORITY}"
    "--donate-level=${DONATE_LEVEL}"
    "--http-port=${HTTP_PORT}"
    "--http-host=${HTTP_HOST}"
    "--http-enabled"
    "--http-access-token=${ACCESS_TOKEN}"
    "--rig-id=${WORKERNAME}"
)

if [[ -n "$POOL_PASS" ]]; then
    args+=("--pass=${POOL_PASS}")
fi

if [[ "$NICEHASH" == "true" ]]; then
    args+=(--nicehash)
fi

if [[ -n "$ALGO" && -z "$COIN" ]]; then
    args+=("--algo=${ALGO}")
elif [[ -n "$COIN" ]]; then
    args+=("--coin=${COIN}")
fi

if [[ -n "$CUDA_BF" ]]; then
    args+=("--cuda-bfactor-hint=${CUDA_BF}")
fi

if [[ "$CUDA" == "true" ]]; then
    if [[ ! -e /dev/nvidia0 && ! -e /dev/nvidiactl ]]; then
        echo -e "\033[31mWARNING: CUDA=true but no NVIDIA GPU device is exposed to the container.\033[0m" >&2
        echo "  Docker / Docker Desktop: add '--gpus all'" >&2
        echo "  Podman (CDI): add '--device nvidia.com/gpu=all'" >&2
    fi
    args+=(--cuda "--cuda-loader=${CUDA_LOADER}")
fi

if [[ "$OPENCL" == "true" ]]; then
    args+=(--opencl)
fi

if [[ "$NO_CPU" == "true" ]]; then
    args+=(--no-cpu)
fi

# Start xmrig with the configured options. Extra arguments are forwarded so
# that flags can be added without overriding the entrypoint, e.g.:
#   docker run ... ghcr.io/metal3d/xmrig xmrig --tls
if [[ $# -eq 0 ]] || [[ "$1" == "xmrig" || "$1" == "/xmrig/xmrig" ]]; then
    if [[ $# -gt 0 ]]; then
        shift
    fi
    exec xmrig "${args[@]}" "$@"
fi

exec "$@"
