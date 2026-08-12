# Version is not hardcoded: update.sh resolves the latest GitHub release and
# passes it via --build-arg VERSION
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
