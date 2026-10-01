FROM debian:trixie

# Tooling environment for the `sbom` rule: trivy from upstream releases (trivy
# is not packaged in Debian), plus python3/jq for the enrichment helpers.
# The version is pinned for reproducible environments; override with
# --build-arg when a specific scanner version is the fleet contract.
ARG TRIVY_VERSION=v0.76.1

RUN apt-get update
RUN apt-get install -y --no-install-recommends \
      ca-certificates curl zip python3 jq
RUN rm -rf /var/lib/apt/lists/*

RUN curl -fsSL \
      "https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh" \
      | sh -s -- -b /usr/local/bin "${TRIVY_VERSION}"
RUN trivy --version

WORKDIR /work
