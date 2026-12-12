# Stage 1: Build the Go binary
FROM --platform=$BUILDPLATFORM golang:1.27.5-alpine@sha256:116c17d8c68fa18fe4d06e6701246279c4640780f2b45d91282fa33b3bc8e3b1 AS builder

RUN apk add --no-cache git ca-certificates

ARG TARGETOS TARGETARCH

WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download

COPY . .

# Build with full static linking for minimal containers
RUN CGO_ENABLED=0 GOOS=$TARGETOS GOARCH=$TARGETARCH \
    go build -ldflags="-s -w -extldflags=-static" \
    -o /hue-control ./cmd/hue-control/

# Create minimal /etc/passwd so Go's os.UserHomeDir() works
RUN echo "root:x:0:0:root:/root:/bin/false" > /etc/minimal-passwd

# Stage 2: Minimal runtime image
FROM scratch

# Set HOME so os.UserHomeDir() returns /root for config persistence
ENV HOME=/root

# Copy CA certificates for HTTPS calls to Hue Bridge
COPY --from=builder /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/

COPY --from=builder /hue-control /hue-control

# Minimal /etc/passwd for Go's os/user.Current() to find root's home
COPY --from=builder /etc/minimal-passwd /etc/passwd

ENTRYPOINT ["/hue-control"]
CMD ["mcp"]