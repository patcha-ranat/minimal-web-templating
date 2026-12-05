# menu-omakase: static site served by a tiny nginx (~20 MB).
# Build from the repo root:  docker build -f apps/menu-omakase/Dockerfile .
# Contract with the infra (terraform/): listen on 80, answer /health with 200.
# 1.30 = nginx stable line; rebuilding picks up its security patches.
FROM nginx:1.30-alpine

# Rendered to /etc/nginx/conf.d/default.conf at start-up (fills in RATE_LIMIT_KEY)
COPY docker/default.conf.template /etc/nginx/templates/default.conf.template
COPY docker/security-headers.conf /etc/nginx/snippets/security-headers.conf
# Only the public site goes in the image. Everything in site/ is visible to anyone: no secrets here.
COPY apps/menu-omakase/site/ /usr/share/nginx/html/
RUN find /usr/share/nginx/html -name '.*' -delete

# Safe default: rate-limit by socket IP. Terraform switches it to $client_ip behind Cloud Run / CloudFront.
ENV RATE_LIMIT_KEY=\$remote_addr

EXPOSE 80
HEALTHCHECK --interval=30s --timeout=3s CMD wget -qO- http://127.0.0.1/health || exit 1
