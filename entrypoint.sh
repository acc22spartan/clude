#!/bin/sh
set -e

: "${UUID:?UUID env var is required}"
: "${PORT:=8080}"
if [ -z "$WS_PATH" ]; then
  WS_PATH="/$(head -c 16 /dev/urandom | od -An -tx1 | tr -d ' \n' | cut -c1-8)"
fi
export PORT WS_PATH

cat > /tmp/xray.json <<EOF
{
  "log": { "loglevel": "warning" },
  "inbounds": [{
    "listen": "127.0.0.1",
    "port": 10000,
    "protocol": "vless",
    "settings": { "clients": [{ "id": "$UUID" }], "decryption": "none" },
    "streamSettings": { "network": "ws", "wsSettings": { "path": "$WS_PATH" } }
  }],
  "outbounds": [
    { "protocol": "freedom", "tag": "direct" },
    { "protocol": "blackhole", "tag": "block" }
  ],
  "routing": { "rules": [
    { "type": "field", "ip": ["geoip:private"], "outboundTag": "block" }
  ]}
}
EOF

cat > /tmp/nginx.tpl <<'EOF'
worker_processes 1;
pid /tmp/nginx.pid;
events { worker_connections 1024; }
http {
  access_log off;
  error_log /dev/stderr warn;
  server {
    listen ${PORT};
    location ${WS_PATH} {
      proxy_pass http://127.0.0.1:10000;
      proxy_http_version 1.1;
      proxy_set_header Upgrade $http_upgrade;
      proxy_set_header Connection "upgrade";
      proxy_set_header Host $host;
      proxy_read_timeout 3600s;
      proxy_buffering off;
    }
    location / {
      root /usr/share/nginx/html;
      index index.html;
    }
  }
}
EOF
envsubst '${PORT} ${WS_PATH}' < /tmp/nginx.tpl > /tmp/nginx.conf

xray run -config /tmp/xray.json &
exec nginx -c /tmp/nginx.conf -g 'daemon off;'