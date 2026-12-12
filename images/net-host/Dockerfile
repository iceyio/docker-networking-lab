FROM alpine:3.21

LABEL org.opencontainers.image.source="https://github.com/isaiah76/docker-networking-lab" \
      org.opencontainers.image.description="Lightweight Alpine Linux host and switch image for Docker Network Lab" \
      org.opencontainers.image.licenses="MIT OR Apache-2.0"

RUN apk add --no-cache \
    bash \
    bind-tools \
    curl \
    ethtool \
    iperf3 \
    iproute2 \
    iptables \
    iputils \
    jq \
    mtr \
    tcpdump \
    traceroute

CMD ["sleep", "infinity"]
