# Small static site served by nginx as a non-root user.
FROM nginxinc/nginx-unprivileged:stable-alpine

ARG APP_VERSION=local

# Build steps run as root. The container itself runs as the nginx user (101).
USER root

# Pull in the latest Alpine security fixes so the image scan has less to report.
RUN apk upgrade --no-cache

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY site/ /usr/share/nginx/html/
RUN echo "${APP_VERSION}" > /usr/share/nginx/html/version.txt \
 && chmod -R a+rX /usr/share/nginx/html /etc/nginx/conf.d

USER 101

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD wget -q -O /dev/null http://localhost:8080/health || exit 1
