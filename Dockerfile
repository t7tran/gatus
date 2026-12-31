FROM twinproduction/gatus:v5.38.0 AS gatus

# The same release, built again with a current Go and current modules: a Gatus release keeps the ones
# it was built with, and the CVEs found in them since. Go checks every module against its checksum
# database. When GATUS_VERSION moves (the tag above with it), drop any module here that it has caught up with.
FROM golang:1.27.5-alpine AS gatus-build

ENV GATUS_VERSION=v5.38.0 CGO_ENABLED=0
WORKDIR /src
RUN go mod init build && \
    go get github.com/TwiN/gatus/v5@$GATUS_VERSION \
           github.com/andybalholm/brotli@v1.3.0 \
           github.com/go-jose/go-jose/v4@v4.1.9 \
           github.com/gofiber/fiber/v2@v2.52.14 \
           github.com/klauspost/compress@v1.21.0 \
           golang.org/x/crypto@v0.62.0 \
           golang.org/x/image@v0.49.0 \
           golang.org/x/net@v0.65.0 \
           golang.org/x/text@v0.45.0 \
           google.golang.org/grpc@v1.86.0 && \
    go build -trimpath -ldflags="-s -w" -o /gatus github.com/TwiN/gatus/v5

FROM alpine:3.25.1 AS builder

COPY ./rootfs /build/
COPY --from=gatus-build /gatus /build/usr/local/bin/gatus
COPY --from=gatus /config/config.yaml /build/config/config.yaml
COPY --from=gatus /etc/ssl/certs/ca-certificates.crt /build/etc/ssl/certs/ca-certificates.crt

FROM alpine:3.25.1

COPY --from=builder /build /

RUN addgroup gatus && adduser -u 1000 -S -D -G gatus gatus && \
# the base image waits for its next release, so take the fixes Alpine has published since
    apk upgrade --no-cache && \
# install unbound
    apk add --no-cache bash unbound && \
# clean up
    rm -rf /apk /tmp/* /var/cache/apk/*

USER gatus

ENTRYPOINT ["entrypoint"]
