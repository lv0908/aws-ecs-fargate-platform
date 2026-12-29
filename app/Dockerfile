# Small static site served by nginx as a non-root user.
FROM nginxinc/nginx-unprivileged:stable-alpine

# Pull in the latest Alpine security fixes so the image scan has less to report.
USER root
RUN apk upgrade --no-cache
USER 101

ARG APP_VERSION=local

COPY --chown=101:101 nginx.conf /etc/nginx/conf.d/default.conf
COPY --chown=101:101 site/ /usr/share/nginx/html/
RUN echo "${APP_VERSION}" > /usr/share/nginx/html/version.txt

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD wget -q -O /dev/null http://localhost:8080/health || exit 1
