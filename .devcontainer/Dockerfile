FROM mcr.microsoft.com/devcontainers/python:3.14-bookworm

RUN apt-get update && export DEBIAN_FRONTEND=noninteractive \
     && apt-get -y install libgmp-dev libmpfr-dev libmpc-dev

# docker-in-docker resolves Compose by talking to GitHub and then downloading
# release assets. Those transfers stall in some container networks, so Compose
# is installed from the Microsoft apt repo. Buildx stays on the feature path
# because devcontainer.json currently sets installDockerBuildx to true.
RUN apt-get update && export DEBIAN_FRONTEND=noninteractive \
     && apt-get -y install --no-install-recommends ca-certificates curl gnupg \
     && architecture="$(dpkg --print-architecture)" \
     && curl -fsSL https://packages.microsoft.com/keys/microsoft.asc -o /tmp/microsoft.asc \
     && curl -fsSL https://packages.microsoft.com/keys/microsoft-rolling.asc -o /tmp/microsoft-rolling.asc \
     && cat /tmp/microsoft.asc /tmp/microsoft-rolling.asc | gpg --dearmor > /usr/share/keyrings/microsoft-archive-keyring.gpg \
     && rm -f /tmp/microsoft.asc /tmp/microsoft-rolling.asc \
     && echo "deb [arch=${architecture} signed-by=/usr/share/keyrings/microsoft-archive-keyring.gpg] https://packages.microsoft.com/repos/microsoft-debian-bookworm-prod bookworm main" > /etc/apt/sources.list.d/microsoft.list \
     && apt-get update \
     && apt-get -y install --no-install-recommends moby-compose \
     && ln -sf /usr/libexec/docker/cli-plugins/docker-compose /usr/local/bin/docker-compose \
     && docker-compose version
