# Xmrig - Monero Miner in Docker

[Xmrig](https://xmrig.com/) is an open-source project for mining Monero cryptocurrency. It allows you to mine locally
for a pool and receive Monero for your efforts.

Here, you can launch Xmrig in a Podman or Docker container and easily run it on Kubernetes, or your local computer
using standard Docker or Podman commands.

## Getting Started

To mine for **your wallet**, you need a Monero wallet (see [MyMonero](https://mymonero.com/)) and follow the
instructions below to configure the container accordingly.

### Launching Xmrig

```bash
docker run --rm -it ghcr.io/metal3d/xmrig:latest
# podman
podman run --rm -it ghcr.io/metal3d/xmrig:latest
```

By default, without any options, you will mine for me, which is a way to support the project. To mine for **your
wallet**, modify the options using environment variables:

```bash
export POOL_URL="your pool URL"
export POOL_USER="Your public Monero address"
export POOL_PASS="can be empty for some pools, otherwise use it as miner ID"
export DONATE_LEVEL="Xmrig project donation in percent, default is 5"

# Update the image
docker pull ghcr.io/metal3d/xmrig:latest
# or with podman
podman pull ghcr.io/metal3d/xmrig:latest

# Launch the Docker container
docker run --name miner --rm -it \
    -e POOL_URL="$POOL_URL" \
    -e POOL_USER="$POOL_USER" \
    -e POOL_PASS="$POOL_PASS" \
    -e DONATE_LEVEL="$DONATE_LEVEL" \
    ghcr.io/metal3d/xmrig:latest

# or with podman
podman run --name miner --rm -it \
    -e POOL_URL="$POOL_URL" \
    -e POOL_USER="$POOL_USER" \
    -e POOL_PASS="$POOL_PASS" \
    -e DONATE_LEVEL="$DONATE_LEVEL" \
    ghcr.io/metal3d/xmrig:latest
```

`DONATE_LEVEL` is **not a donation to me**, it's the donation included in the Xmrig project to support its developers.
Please leave it at the default value of 5 or higher to contribute to the project.

Press `CTRL+C` to stop the container, and it will be automatically removed.

Extra Xmrig options can be forwarded after the `xmrig` command, without overriding the entrypoint:

```bash
docker run --rm -it -e POOL_USER="$POOL_USER" \
    ghcr.io/metal3d/xmrig:latest xmrig --tls
```

### Environment Variables

- `POOL_USER`: your wallet address (default is mine)
- `POOL_URL`: the pool address (default is `xmr.k8s.metal3d.org:8080`)
- `POOL_PASS`: the pool password (default for the default wallet is `donator` + UUID)
- `WORKERNAME`: rig identifier sent to the pool (default is a generated `worker_<random>`)
- `DONATE_LEVEL`: percentage of donation to the Xmrig.com project (leave the default at 5 or higher)
- `PRIORITY`: CPU priority (0=idle, 1=normal, 2 to 5 for higher priority)
- `THREADS`: number of threads to start (default is 0, meaning automatic)
- `THREAD_DIVISOR`: divisor used to compute the thread count when `THREADS=0` (default is 2)
- `ACCESS_TOKEN`: Bearer access token for the Xmrig API on port 3000 (default is a generated UUID)
- `HTTP_HOST`: API listen address (default is `0.0.0.0`)
- `HTTP_PORT`: API listen port (default is `3000`)
- `ALGO`: mining algorithm (default is empty, refer to [Xmrig documentation](https://xmrig.com/docs/algorithms))
- `COIN`: coin option instead of algorithm (default is empty)
- `NICEHASH`: enable NiceHash support (default is `true`)
- `CUDA`: activate CUDA (set to `"true"`). Requires GPU sharing to containers (see [Using CUDA](#using-cuda))
- `CUDA_LOADER`: path to the CUDA plugin (default is `/xmrig/libxmrig-cuda.so`)
- `CUDA_BF`: CUDA autoconfig bfactor hint (passed as `--cuda-bfactor-hint`)
- `OPENCL`: activate OpenCL (set to `"true"`)
- `NO_CPU`: deactivate computation on CPU (useful for mining only on CUDA or OpenCL)

## Using CUDA

The image contains the Xmrig CUDA plugin and the NVRTC runtime, but **not** NVIDIA driver libraries: they must be
provided by the host through the NVIDIA Container Toolkit (Docker) or CDI (Podman).

### Docker

With Docker (including Docker Desktop with WSL 2), pass the GPU with `--gpus all`:

```bash
docker run --rm -it \
    --gpus all \
    -e CUDA=true \
    ghcr.io/metal3d/xmrig:latest
```

### Podman

With Podman, use the CDI device name:

```bash
podman run --rm -it \
    --device nvidia.com/gpu=all \
    --security-opt=label=disable \
    -e CUDA=true \
    ghcr.io/metal3d/xmrig:latest
```

`--device nvidia.com/gpu=all` is Podman CDI syntax. Docker rejects it with an error such as
`nvidia.com/gpu=all is not an absolute path`; use `--gpus all` instead.

To compute only on GPU (not recommended due to frequent GPU errors), add `-e NO_CPU=true`.

### WSL 2 notes

Docker Desktop on WSL 2 uses the NVIDIA driver installed on Windows. Install a recent NVIDIA driver with WSL support
and pass `--gpus all`; you do not need to install the CUDA toolkit inside the WSL distribution for the container to
use the GPU.

If an older version of this image fails with a mount error such as
`libnvidia-ml.so.1: file exists`, pull the latest image. Driver libraries are no longer bundled inside the image.

## Notes about MSR (Model-Specific Registers)

XMRig can tune CPU Model-Specific Registers (MSR) to disable hardware prefetchers, which improves RandomX hashrate.
This is optional: if it is not available, XMRig logs
`FAILED TO APPLY MSR MOD, HASHRATE WILL BE LOW` and continues mining.

On Linux, XMRig needs:

- the host `msr` kernel module loaded with write access;
- access to `/dev/cpu/*/msr` and `CAP_SYS_RAWIO`, usually granted by running a privileged container as root.

Load the module on the **host** before starting the container:

```bash
sudo modprobe msr allow_writes=on
```

Then run the container with `--privileged` (replace `podman` with `docker` if needed):

```bash
# Basic mining with CPU
sudo podman run --rm -it \
    --privileged \
    ghcr.io/metal3d/xmrig:latest

# To use CUDA devices
sudo podman run --rm -it \
    --privileged \
    --device nvidia.com/gpu=all \
    -e CUDA=true \
    ghcr.io/metal3d/xmrig:latest
```

`--privileged` gives the container broad access to the host: only use it if you need MSR tuning and trust the image.
With rootless Podman, privileged mode is restricted by user namespaces and MSR writes may still be refused; run
Podman with `sudo` (rootful) or disable MSR.

To disable MSR and run without `--privileged`, pass the XMRig option explicitly:

```bash
docker run --rm -it \
    ghcr.io/metal3d/xmrig:latest xmrig --randomx-wrmsr=-1
```

MSR changes are not persistent: XMRig restores the original values on exit, and a reboot resets them.

## Building the image

The Dockerfile builds Xmrig and the CUDA plugin from source. The default versions are defined in the `Makefile`:

```bash
make build
make run
# CUDA with Podman CDI
make run-cuda
```

You can override versions or the container engine on the command line:

```bash
make build VERSION=6.27.0 CUDA_PLUGIN_VERSION=6.22.1 CUDA_VERSION=11.5 CC=docker
```

## Release process

Commits follow the [Conventional Commits](https://www.conventionalcommits.org/) format so `git-cliff` can group
changes in the changelog (`make changelog`).

Publishing a GitHub release triggers two workflows:

- `release.yaml` generates the release notes from git history with `git-cliff`;
- `docker-build.yaml` builds and pushes the image to `ghcr.io/metal3d/docker-xmrig`.
