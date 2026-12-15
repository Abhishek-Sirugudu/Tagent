# Build multi-arch image compatible with amd64 and arm64
 docker buildx build --load --platform linux/amd64,linux/arm64 -t tagent/ai-agent-station-study-app:1.0 -f ./Dockerfile .