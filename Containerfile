FROM almalinux:10-minimal AS base


RUN microdnf update -y && \
    microdnf install -y \
    wget \
    git \
    tar \
    xz \
    gzip \
    unzip \
    which \
    vim-minimal \
    iproute \
    util-linux \
    libcap \
    gcc \
    lld \
    jq \
    && \
    microdnf clean all

# Grant the 'ip' binary network capabilities
RUN setcap cap_net_admin+ep $(which ip)

RUN useradd -m -s /bin/bash opencode-user && \
    ln -s /tmp/cache /home/opencode-user/.cache && \
    mkdir -p /workspace && \
    chown -h opencode-user:opencode-user /workspace /home/opencode-user/.cache

############# go #############

ARG GO_VERSION=go1.27.5
RUN wget -P /tmp https://go.dev/dl/${GO_VERSION}.linux-amd64.tar.gz && \
    rm -rf /usr/local/go && \
    tar -C /usr/local -xzf /tmp/${GO_VERSION}.linux-amd64.tar.gz && \
    rm /tmp/${GO_VERSION}.linux-amd64.tar.gz

ENV GOPATH="/tmp/go"
ENV GOCACHE="/tmp/go/cache"
ENV GOMODCACHE="/tmp/go/modcache"

ENV PATH="/usr/local/go/bin:${PATH}"

############# zig #############

ARG ZIG_VERSION=0.17.1
RUN wget -O /tmp/zig.tar.xz https://ziglang.org/download/${ZIG_VERSION}/zig-x86_64-linux-${ZIG_VERSION}.tar.xz && \
    rm -rf /usr/local/zig && \
    mkdir /tmp/zig && \
    tar -C /tmp/zig -xf /tmp/zig.tar.xz && \
    mv /tmp/zig/zig-x86_64-linux-${ZIG_VERSION} /usr/local/zig && \
    ln -s /usr/local/zig/zig /usr/local/bin/zig && \
    rm -rf /tmp/zig /tmp/zig.tar.xz

ENV ZIG_LOCAL_CACHE_DIR="/tmp/zig-cache"
ENV ZIG_GLOBAL_CACHE_DIR="/tmp/zig-global-cache"

############# rust #############

ARG RUST_VERSION=1.100.1
ENV RUSTUP_HOME="/usr/local/rustup"
RUN export CARGO_HOME="/usr/local/cargo" && \
    wget -qO- https://sh.rustup.rs | sh -s -- -y --no-modify-path --default-toolchain ${RUST_VERSION} && \
    chmod -R a+rx /usr/local/rustup /usr/local/cargo

ENV CARGO_HOME="/tmp/cargo"
ENV CARGO_TARGET_DIR="/tmp/cargo/target"
ENV RUSTFLAGS="-C link-arg=-fuse-ld=lld"

ENV PATH="/tmp/cargo/bin:/usr/local/cargo/bin:${PATH}"

############# bun #############

ARG BUN_VERSION=1.4.5
RUN wget -O /tmp/bun.zip https://github.com/oven-sh/bun/releases/download/bun-v${BUN_VERSION}/bun-linux-x64.zip && \
    rm -rf /usr/local/bun && \
    mkdir /tmp/bun-extract && \
    unzip -q /tmp/bun.zip -d /tmp/bun-extract && \
    mv /tmp/bun-extract/bun-linux-x64 /usr/local/bun && \
    chmod 755 /usr/local/bun/bun && \
    ln -s /usr/local/bun/bun /usr/local/bin/bun && \
    ln -s /usr/local/bun/bun /usr/local/bin/bunx && \
    rm -rf /tmp/bun-extract /tmp/bun.zip

ENV BUN_INSTALL="/tmp/bun"
ENV BUN_INSTALL_CACHE_DIR="/tmp/bun/cache"
ENV PATH="/tmp/bun/bin:${PATH}"

############# node #############

ARG NODE_VERSION=v26.15.0
RUN wget -O /tmp/node.tar.xz https://nodejs.org/dist/${NODE_VERSION}/node-${NODE_VERSION}-linux-x64.tar.xz && \
    rm -rf /usr/local/node && \
    mkdir /usr/local/node && \
    tar -C /usr/local/node --strip-components=1 -xf /tmp/node.tar.xz && \
    rm /tmp/node.tar.xz

ENV NPM_CONFIG_CACHE="/tmp/npm/cache"
ENV PATH="/usr/local/node/bin:${PATH}"

############# ripgrep #############

ARG RIPGREP_VERSION=15.1.0
RUN wget -O /tmp/rg.tar.gz https://github.com/BurntSushi/ripgrep/releases/download/${RIPGREP_VERSION}/ripgrep-${RIPGREP_VERSION}-x86_64-unknown-linux-musl.tar.gz && \
    tar -C /tmp -xzf /tmp/rg.tar.gz && \
    mv /tmp/ripgrep-${RIPGREP_VERSION}-x86_64-unknown-linux-musl/rg /usr/local/bin/rg && \
    rm -rf /tmp/rg.tar.gz /tmp/ripgrep-${RIPGREP_VERSION}-x86_64-unknown-linux-musl

############# uv #############

ARG UV_VERSION=0.13.9
RUN wget -O /tmp/uv.tar.gz https://github.com/astral-sh/uv/releases/download/${UV_VERSION}/uv-x86_64-unknown-linux-musl.tar.gz && \
    tar -C /tmp -xzf /tmp/uv.tar.gz && \
    mv /tmp/uv-x86_64-unknown-linux-musl/uv /tmp/uv-x86_64-unknown-linux-musl/uvx /usr/local/bin/ && \
    rm -rf /tmp/uv.tar.gz /tmp/uv-x86_64-unknown-linux-musl

ENV UV_CACHE_DIR="/tmp/uv/cache"
ENV UV_TOOL_DIR="/tmp/uv/tools"
ENV UV_PYTHON_INSTALL_DIR="/tmp/uv/python"

COPY --chmod=755 entrypoint.sh /usr/local/bin/entrypoint.sh

WORKDIR /workspace

############# opencode #############

FROM base AS opencode

# Releases: https://github.com/anomalyco/opencode/tags
ARG OPENCODE_VERSION=2.5.1
RUN wget -O /tmp/install https://opencode.ai/v2/install && \
    HOME=/opt/opencode bash /tmp/install --version ${OPENCODE_VERSION} && \
    chmod 755 /opt/opencode/.opencode/bin/opencode && \
    rm -f /tmp/install

ENV PATH="/opt/opencode/.opencode/bin:${PATH}"
ENV AGENT="opencode"

USER opencode-user
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]

############# claude #############

FROM base AS claude

# Releases: https://downloads.claude.ai/claude-code-releases/latest
ARG CLAUDE_VERSION=2.1.351
RUN mkdir -p /opt/claude/bin /home/opencode-user/.local/bin /home/opencode-user/.claude /home/opencode-user/.config /etc/claude-code && \
    wget -O /opt/claude/bin/claude https://downloads.claude.ai/claude-code-releases/${CLAUDE_VERSION}/linux-x64/claude && \
    chmod 755 /opt/claude/bin/claude && \
    ln -s /opt/claude/bin/claude /home/opencode-user/.local/bin/claude && \
    ln -s /home/opencode-user/.claude/xdg_config/anthropic /home/opencode-user/.config/anthropic && \
    ln -s /home/opencode-user/.claude/ccstatusline /home/opencode-user/.config/ccstatusline && \
    chown -R opencode-user:opencode-user /home/opencode-user/.local /home/opencode-user/.claude /home/opencode-user/.config

ENV PATH="/opt/claude/bin:/home/opencode-user/.local/bin:${PATH}"
ENV AGENT="claude"

USER opencode-user
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
