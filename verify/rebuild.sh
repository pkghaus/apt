#!/usr/bin/env bash
#
# Rebuild a published package from its record and compare, using debrebuild.
#
#   verify/rebuild.sh <dir holding one package's .buildinfo, .dsc and tarballs>
#
# Everything it needs is published at the same path on buildinfos.pkg.haus:
#
#   B=https://buildinfos.pkg.haus/buildinfo-pool/m/mandown
#   curl -fsSLO $B/mandown_1.0.5.2-2_amd64.buildinfo
#   curl -fsSLO $B/mandown_1.0.5.2-2.dsc
#   curl -fsSLO $B/mandown_1.0.5.2.orig.tar.gz
#   curl -fsSLO $B/mandown_1.0.5.2-2.debian.tar.xz
#
# debrebuild resolves every build dependency from snapshot.debian.org at the
# versions the record names, builds a chroot from exactly those, rebuilds the
# .dsc in it, and checks all four checksums against the .buildinfo. It prints
# "all OK" or names what differed.
#
# The mmdebstrap builder, not the dpkg one: dpkg downgrades the running image to
# the record's versions, which fails once the suite has moved far enough (a
# newer glibc under perl, or a Breaks between two packages it downgrades one
# after the other).

set -euo pipefail

IN="${1:?usage: $0 <dir holding .buildinfo, .dsc and tarballs>}"
IN="$(cd "$IN" && pwd)"
buildinfo="$(find "$IN" -maxdepth 1 -name '*.buildinfo' -print -quit)"
[ -n "$buildinfo" ] || { echo "FATAL: no .buildinfo in $IN" >&2; exit 1; }

IMAGE="${VERIFY_IMAGE:-pkghaus-verify}"

# Captured, and shown only when the build fails: --quiet would drop apt's own
# E: lines there, leaving BuildKit's "exit code: 100" as the only record.
if ! image_log="$(docker build --progress=plain \
        --tag "$IMAGE" "$(dirname "$0")" 2>&1)"; then
    printf '%s\n' "$image_log" | tail -n 40 >&2
    echo "FATAL: could not build the verifier image $IMAGE" >&2
    exit 1
fi

out="$IN/rebuilt"
mkdir -p "$out"

# --privileged for the chroot and its mounts. The builder leaves rebuilt/ owned
# by root, so it goes back to whoever owns the input, or they can't delete it.
# shellcheck disable=SC2016  # expanded inside the container
docker run --rm --privileged \
    --volume "$IN:/p" --workdir /p \
    "$IMAGE" sh -c '
        status=0
        debrebuild --builder=mmdebstrap --buildresult=/p/rebuilt "$1" || status=$?
        chown -R --reference=/p /p/rebuilt
        exit "$status"
    ' sh "$(basename "$buildinfo")"
