#!/bin/sh
# Start the emulator with docker compose, refusing engines older than 28.0.0.
# Older engines can expose 127.0.0.1 published ports to hosts on the same
# L2 network.
# Set AWS_EMULATOR_ALLOW_OLD_DOCKER=1 only if you have added a firewall rule
# (for example in the DOCKER-USER chain) blocking inbound access to port 9297.
# Usage: scripts/up.sh [docker compose up args]   (default: --build)
set -eu

version=$(docker version --format '{{.Server.Version}}' 2>/dev/null) || {
    echo "error: cannot query the Docker Engine version;" \
        "is the daemon running?" >&2
    exit 1
}

major=${version%%.*}
case $major in
'' | *[!0-9]*)
    echo "error: cannot parse Docker Engine version '$version'" >&2
    exit 1
    ;;
esac

if [ "$major" -lt 28 ]; then
    if [ "${AWS_EMULATOR_ALLOW_OLD_DOCKER:-}" = "1" ]; then
        echo "warning: Docker Engine $version is older than 28.0.0;" \
            "relying on your firewall rule for port 9297." >&2
    else
        echo "error: Docker Engine $version is older than 28.0.0." >&2
        echo "On this version a 127.0.0.1 published port can be reached" \
            "from other hosts on the same layer-2 network." >&2
        echo "Upgrade Docker, or block inbound access to port 9297 with" \
            "a firewall rule (see README) and rerun with" \
            "AWS_EMULATOR_ALLOW_OLD_DOCKER=1." >&2
        exit 1
    fi
fi

[ "$#" -gt 0 ] || set -- --build
exec docker compose up "$@"
