FROM golang:1.27.5-trixie@sha256:9e90ede802d84ae4c908cea5ebd9751386bd5c925d94e51c45b38844341e4e50

# The cache volumes inherit the owner of these directories on first mount. They lie in the home directory, because
# the devcontainer CLI changes the owner only there when it maps the user to the one of the host.
RUN useradd --create-home --uid 1000 --shell /bin/bash dev \
    && install -d -o dev -g dev /home/dev/go /home/dev/.cache /home/dev/.cache/go-build

# GOTOOLCHAIN=local fails on a newer go line in go.mod instead of downloading a second toolchain.
ENV GOTOOLCHAIN=local \
    GOPATH=/home/dev/go \
    GOCACHE=/home/dev/.cache/go-build

USER dev
