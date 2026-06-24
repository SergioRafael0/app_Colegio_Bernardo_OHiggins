#!/bin/sh
set -e

: "${BFF_SERVICE_HOST:=bff-service}"
: "${BFF_SERVICE_PORT:=9093}"
: "${API_GATEWAY_HOST:=api-gateway}"
: "${API_GATEWAY_PORT:=9090}"

envsubst '${BFF_SERVICE_HOST} ${BFF_SERVICE_PORT} ${API_GATEWAY_HOST} ${API_GATEWAY_PORT}' \
  < /etc/nginx/conf.d/nginx.conf.template \
  > /etc/nginx/conf.d/default.conf

cat /etc/nginx/conf.d/default.conf

exec nginx -g 'daemon off;'
