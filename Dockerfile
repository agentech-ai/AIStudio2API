FROM ghcr.io/mag1cfall/aistudio2api:latest

USER root
RUN apt-get update && apt-get install -y --no-install-recommends curl nodejs \
    && rm -rf /var/lib/apt/lists/*
COPY sync-auth.sh /usr/local/bin/sync-auth.sh
RUN chmod +x /usr/local/bin/sync-auth.sh

CMD ["/usr/local/bin/sync-auth.sh"]
