# Build from the repository root so the synthetic samples are available to
# include_str! at compile time:
#   docker build -f server/Dockerfile -t brokeyou-server .
#   docker run --rm -p 8080:8080 -e CORS_ORIGINS=https://your-frontend.example brokeyou-server

FROM rust:1.101-slim AS builder
WORKDIR /app
COPY server/Cargo.toml server/Cargo.lock ./server/
COPY samples ./samples
COPY server/src ./server/src
RUN cd server && cargo build --release --locked

FROM debian:bookworm-slim
RUN useradd --create-home --uid 10001 app
COPY --from=builder /app/server/target/release/brokeyou-server /usr/local/bin/brokeyou-server
ENV HOST=0.0.0.0 \
    PORT=8080 \
    LOG_REQUESTS=true
USER app
EXPOSE 8080
CMD ["brokeyou-server"]
