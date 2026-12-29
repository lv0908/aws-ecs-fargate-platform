# Small static site served by nginx as a non-root user.
# Built on plain Alpine with Alpine's own nginx package, so each build picks up
# the latest security fixes from Alpine (the image scan fails on fixable HIGH/CRITICAL issues).
FROM alpine:3.24

ARG APP_VERSION=local

RUN apk upgrade --no-cache \
 && apk add --no-cache nginx \
 && mkdir -p /usr/share/nginx/html

COPY nginx.conf /etc/nginx/nginx.conf
COPY default.conf /etc/nginx/http.d/default.conf
COPY site/ /usr/share/nginx/html/
RUN echo "${APP_VERSION}" > /usr/share/nginx/html/version.txt \
 && chmod -R a+rX /usr/share/nginx/html /etc/nginx

# On Fargate the task mounts an empty volume at /tmp (the only writable path, as the
# root filesystem is read-only). ECS makes that volume root-owned with mode 0755
# unless the image declares it as a VOLUME, in which case it copies the image's
# /tmp with its owner and permissions. Without this, nginx can't write its pid file.
RUN chown nginx:nginx /tmp && chmod 1777 /tmp
VOLUME ["/tmp"]

# Alpine's nginx package creates the nginx user.
USER nginx

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD wget -q -O /dev/null http://localhost:8080/health || exit 1

# -e stderr: log startup errors to stderr instead of a file, so the root filesystem can stay read-only.
CMD ["nginx", "-e", "stderr", "-g", "daemon off;"]
