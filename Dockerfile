ARG XRAY_VERSION=25.3.6
FROM ghcr.io/xtls/xray-core:${XRAY_VERSION} AS xray

FROM alpine:3.20
RUN apk add --no-cache nginx gettext ca-certificates
COPY --from=xray /usr/bin/xray /usr/local/bin/xray
COPY index.html /usr/share/nginx/html/index.html
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh
ENTRYPOINT ["/entrypoint.sh"]