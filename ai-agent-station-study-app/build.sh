# Standard image build for host architecture (amd/arm)
docker build --load -t tagent/ai-agent-station-study-app:1.1 -f ./Dockerfile .

# Build multi-arch image compatible with amd64 and arm64
# docker buildx build --l oad --platform liunx/amd64,linux/arm64 -t tagent/tagent-frame-archetype-app:1.0 -f ./Dockerfile . --push