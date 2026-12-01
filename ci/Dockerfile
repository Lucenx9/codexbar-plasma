# Only repository configuration is copied from the official Neon image.
# KDE neon User Edition (`user` tag), Ubuntu 24.04 Linux/amd64, resolved 2026-12-01.
FROM invent-registry.kde.org/neon/docker-images/plasma@sha256:d3d68f752123ef8cba1e6b7d8aabe606673ad80cf27f6860739d5465b768644c AS neon

# Ubuntu 24.04 multi-platform index, resolved 2026-12-01; builds select Linux/amd64.
FROM ubuntu:24.04@sha256:562111b88caa79c71391c0c4d3c2114a7d5c35915c20561fd893cb1e07929e6b
LABEL org.opencontainers.image.source="https://github.com/Lucenx9/codexbar-plasma"
ENV DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8
COPY --from=neon /etc/apt/keyrings/neon-archive-keyring.asc /etc/apt/keyrings/neon-archive-keyring.asc
COPY --from=neon /etc/apt/sources.list.d/neon.sources /etc/apt/sources.list.d/neon.sources
COPY --from=neon /etc/apt/preferences.d/99-neon-base-files /etc/apt/preferences.d/99-neon-base-files
# Bootstrap HTTPS before ca-certificates is installed in the minimal base.
COPY --from=neon /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/ca-certificates.crt
COPY ci/Dockerfile /tmp/ci-build/ci/Dockerfile
COPY scripts/install-ci-dependencies.sh scripts/install-actionlint.sh /tmp/ci-build/scripts/
# Install and clean in the same layer; consumers do not need APT indexes.
RUN sed -i 's|http://|https://|g' /etc/apt/sources.list.d/ubuntu.sources /etc/apt/sources.list.d/neon.sources \
    && sed -i -E 's#https://(archive|security)\.ubuntu\.com/ubuntu#https://azure.archive.ubuntu.com/ubuntu#g' /etc/apt/sources.list.d/ubuntu.sources \
    && bash /tmp/ci-build/scripts/install-ci-dependencies.sh \
    && cd /tmp/ci-build \
    && sha256sum ci/Dockerfile scripts/install-ci-dependencies.sh scripts/install-actionlint.sh > /usr/local/share/ci-inputs.sha256 \
    && dpkg-query -W > /usr/local/share/ci-packages.txt \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /tmp/ci-build
