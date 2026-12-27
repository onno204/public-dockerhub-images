# Copied from https://github.com/goharbor/harbor/blob/main/make/photon/registry/Dockerfile

# START: https://github.com/goharbor/harbor/blob/main/make/photon/registry/Dockerfile.binary
FROM golang:1.27.5@sha256:3e9fdd830830e9c6005d172aefd8a14aa1fd193c9975c6cb244b7810173f6d1a as go-binary

ENV DISTRIBUTION_DIR /go/src/github.com/docker/distribution
ENV BUILDTAGS include_oss include_gcs
ENV GO111MODULE auto

WORKDIR $DISTRIBUTION_DIR

# RUN git clone https://gitlab.com/gitlab-org/container-registry.git .
RUN git clone -b release/2.8 --single-branch https://github.com/distribution/distribution.git .

# COPY ./onno204/harbor-registry/ $DISTRIBUTION_DIR
COPY --chmod=0755 ./onno204/harbor-registry $DISTRIBUTION_DIR

RUN CGO_ENABLED=0 make PREFIX=/go clean binaries

# START: https://github.com/goharbor/harbor/blob/main/make/photon/registry/Dockerfile.base
FROM photon:5.0@sha256:3d7e9a35fd55277a056d9e1c54841e6b862a8df7e0caa56fa9c0453969f5329d as photon-builder

ENV PGDATA /var/lib/postgresql/data

RUN tdnf install -y shadow >> /dev/null \
  && tdnf clean all \
  && mkdir -p /etc/registry \
  && groupadd -r -g 10000 harbor && useradd --no-log-init -m -g 10000 -u 10000 harbor

# START: https://github.com/goharbor/harbor/blob/main/make/photon/registry/Dockerfile
FROM photon-builder as production

COPY --chmod=0755 ./onno204/harbor-common/install_cert.sh /home/harbor
COPY --chmod=0755 ./onno204/harbor-registry/entrypoint.sh /home/harbor
COPY --chmod=0755 --from=go-binary /go/src/github.com/docker/distribution/bin/registry /usr/bin/registry_DO_NOT_USE_GC

RUN chown -R harbor:harbor /etc/pki/tls/certs \
  && chown harbor:harbor /home/harbor/entrypoint.sh && chmod u+x /home/harbor/entrypoint.sh \
  && chown harbor:harbor /home/harbor/install_cert.sh && chmod u+x /home/harbor/install_cert.sh \
  && chown harbor:harbor /usr/bin/registry_DO_NOT_USE_GC && chmod u+x /usr/bin/registry_DO_NOT_USE_GC

RUN mkdir -p /etc/harbor/ssl
RUN chown -R harbor:harbor /etc/harbor/ssl

HEALTHCHECK CMD curl --fail -s http://localhost:5000 || curl -k --fail -s https://localhost:5443 || exit 1

USER harbor

ENTRYPOINT ["/home/harbor/entrypoint.sh"]

VOLUME ["/storage"]