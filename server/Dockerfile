# Build stage
FROM golang:1.22-alpine AS build
WORKDIR /src
COPY go.mod ./
COPY *.go ./
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /out/server .

# Run stage
FROM alpine:3.20
RUN apk add --no-cache ca-certificates && adduser -D -H -u 10001 app
WORKDIR /app
RUN chown app:app /app
COPY --from=build --chown=app:app /out/server /app/server
COPY --chown=app:app brain /app/brain
USER app
ENV PORT=5600
EXPOSE 5600
ENTRYPOINT ["/app/server"]
