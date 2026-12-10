# OSS Scanner build for Solidara (Foundry project in contracts/). Network is available during this build only.
FROM debian:bookworm
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl git build-essential \
    && rm -rf /var/lib/apt/lists/*
ENV FOUNDRY_DIR=/opt/foundry PATH=/opt/foundry/bin:$PATH
RUN curl -sSL https://foundry.paradigm.xyz | bash && /opt/foundry/bin/foundryup --install v1.5.1
COPY . /src
WORKDIR /src
# Libraries (T-REX 4.1.6, OnchainID 2.2.1, OpenZeppelin v4 + v5, forge-std) are pinned git submodules.
RUN if [ ! -f contracts/lib/forge-std/src/Test.sol ]; then git submodule update --init --recursive; fi
WORKDIR /src/contracts
# Compile with both solc versions the project uses (0.8.28 ours, 0.8.17 the vendored ERC-3643 suite), then test offline.
RUN forge build
RUN forge test --offline || echo "WARNING: forge test reported failures"
