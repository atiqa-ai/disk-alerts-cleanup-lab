# Minimal build fixture for the existing self-hosted CI workflow.
# This is not a copy of the user's original Dockerfile.
FROM alpine:3.20
CMD ["sh", "-c", "echo 'Disk Lab CI build fixture'"]
