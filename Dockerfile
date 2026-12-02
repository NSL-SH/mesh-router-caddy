# Caddy with caddy-docker-proxy (labels → config) and the acme-dns DNS provider
# (DNS-01 wildcard certs through mesh-router-backend's /acme-dns API).
# Pinned: Caddy + docker-proxy are the versions the floating ci-alpine tag shipped in 1.2.7.
FROM caddy:2.11.4-builder-alpine AS build

# caddy-docker-proxy v2.13.1 with patches/caddy-docker-proxy applied (README, "Patched
# caddy-docker-proxy"). The commit is the v2.13.1 tag's, checked after the clone so a moved
# tag fails the build instead of changing the code. The patch's regression test runs here:
# no image is built if the fix does not hold.
ARG CDP_VERSION=v2.13.1
ARG CDP_COMMIT=2434d713b4906d12f3379ecb8a584e0ef97e6039
COPY patches/caddy-docker-proxy /patches/caddy-docker-proxy
RUN git clone --quiet --depth 1 --branch "$CDP_VERSION" \
        https://github.com/lucaslorentz/caddy-docker-proxy /src/caddy-docker-proxy \
    && cd /src/caddy-docker-proxy \
    && test "$(git rev-parse HEAD)" = "$CDP_COMMIT" \
    && git apply /patches/caddy-docker-proxy/*.patch \
    && go test -count=1 -run 'TestUpdate_|TestPrepareServerConfig' .

RUN xcaddy build v2.11.4 \
      --with github.com/lucaslorentz/caddy-docker-proxy/v2=/src/caddy-docker-proxy \
      --with github.com/caddy-dns/acmedns@v0.7.0

# Same layout as lucaslorentz/caddy-docker-proxy: alpine, /bin/caddy, XDG dirs, no VOLUME.
FROM alpine:3.24
RUN apk add --no-cache ca-certificates inotify-tools curl jq
COPY --from=build /usr/bin/caddy /bin/caddy
ENV XDG_CONFIG_HOME=/config XDG_DATA_HOME=/data
EXPOSE 80 443 2019

COPY Caddyfile /etc/caddy/Caddyfile
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
