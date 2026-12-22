# Shared by the image builder and the native SDK extraction scripts.
container_engine() {
    if [ -n "${CONTAINER_ENGINE:-}" ]; then
        command -v "$CONTAINER_ENGINE" >/dev/null 2>&1 || {
            echo "Container engine not found: $CONTAINER_ENGINE" >&2
            return 1
        }
        printf '%s\n' "$CONTAINER_ENGINE"
    elif command -v docker >/dev/null 2>&1; then
        echo docker
    elif command -v podman >/dev/null 2>&1; then
        echo podman
    else
        echo 'Install Docker or Podman' >&2
        return 1
    fi
}
