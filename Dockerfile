# Runs both processes: the 5-minute updater and the web server (run.sh).
#
# Built and published by .github/workflows/docker-publish.yml whenever a
# vX.Y.Z tag is pushed; see "Deploying" in README.md.
FROM python:3.12-slim

LABEL org.opencontainers.image.title="whichneo" \
      org.opencontainers.image.description="WhichNEO observer board"

# tzdata is required -- the board renders Visnjan local time.
RUN apt-get update && apt-get install -y --no-install-recommends tzdata \
    && rm -rf /var/lib/apt/lists/*

# Run as an unprivileged user. uid/gid 1100 match the account that owns the
# board's data directory on epyc, so a bind-mounted data/ needs no chown.
ARG APP_UID=1100
ARG APP_GID=1100
RUN groupadd --gid "$APP_GID" whichneo \
    && useradd --uid "$APP_UID" --gid "$APP_GID" --create-home --shell /usr/sbin/nologin whichneo

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY . .
# data/ and plans/ are runtime state (see .dockerignore); create them owned by
# the app user so the image also works without volumes.
RUN mkdir -p /app/data /app/plans && chown whichneo:whichneo /app/data /app/plans

# Persist the database, the ephemeris cache and the nightly plan files.
VOLUME ["/app/data", "/app/plans"]

ENV WHICHNEO_HOST=0.0.0.0 WHICHNEO_PORT=8080 PYTHONUNBUFFERED=1
EXPOSE 8080

USER whichneo

HEALTHCHECK --interval=60s --timeout=10s --start-period=120s \
  CMD python3 -c "import urllib.request,sys; \
      sys.exit(0 if urllib.request.urlopen('http://127.0.0.1:8080/status', timeout=8).status==200 else 1)"

CMD ["./run.sh"]
