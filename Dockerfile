# 版本不写死:由 update.sh 从 GitHub 最新 release 动态解析后通过 --build-arg 传入
ARG VERSION

FROM docker.io/library/debian:bookworm-slim AS builder
ARG VERSION
RUN test -n "$VERSION" && \
    apt-get update && apt-get install -y --no-install-recommends curl ca-certificates && \
    rm -rf /var/lib/apt/lists/*
RUN test -n "$VERSION" && \
    curl -fsSL -o /tmp/cli.tar.gz \
      "https://github.com/localsend/localsend/releases/download/${VERSION}/LocalSend-CLI-${VERSION#v}-linux-x86-64.tar.gz" && \
    tar xzf /tmp/cli.tar.gz -C /usr/local/bin/ && \
    chmod +x /usr/local/bin/localsend-cli

FROM docker.io/library/debian:bookworm-slim
RUN useradd -u 1000 -m localsend
COPY --from=builder /usr/local/bin/localsend-cli /usr/local/bin/localsend-cli
USER localsend
ENTRYPOINT ["/usr/local/bin/localsend-cli"]
