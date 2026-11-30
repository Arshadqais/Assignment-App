FROM python:3.12-alpine AS trust
FROM ubuntu:24.04
COPY --from=trust /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/ca-certificates.crt
RUN --mount=type=secret,id=apt_ca,target=/run/secrets/apt_ca,mode=0444 \
    set -eu; \
    if [ -f /run/secrets/apt_ca ]; then \
      printf 'Acquire::https::CaInfo "/run/secrets/apt_ca";\n' > /etc/apt/apt.conf.d/99build-ca; \
    fi; \
    sed -i 's|http://|https://|g' /etc/apt/sources.list.d/ubuntu.sources; \
    apt-get -o APT::Update::Error-Mode=any update; \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends dotnet-sdk-8.0; \
    rm -rf /var/lib/apt/lists/* /etc/apt/apt.conf.d/99build-ca
