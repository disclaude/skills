#!/usr/bin/env bash
# Copies the working tree into a volume, so that the container sees neither .git nor the files excluded here.
set -euo pipefail
# Keeps the tar of macOS from adding AppleDouble files (._*).
export COPYFILE_DISABLE=1

SOURCE="${1:?usage: $0 <localWorkspaceFolder> <volumeName>}"
VOLUME="${2:?usage: $0 <localWorkspaceFolder> <volumeName>}"
IMAGE="alpine:3.24@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf"

docker volume create "$VOLUME" >/dev/null
# Emptied first: otherwise a file deleted in the working tree would still be compiled in the volume.
tar -C "$SOURCE" --exclude=.git --exclude=.env --exclude='.env.*' --exclude=node_modules -cf - . \
  | docker run --rm -i --network none -v "$VOLUME":/dst "$IMAGE" \
    sh -c 'find /dst -mindepth 1 -delete && tar -xf - -C /dst'
