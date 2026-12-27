FROM maven:3.9.16-eclipse-temurin-25@sha256:93b8a14ea2f412782e4e842651273b4d903e35cc496284f178fbbe2d67d00976

# UID 1000 belongs to the user ubuntu of the base image. The cache volume inherits the owner of .m2 on first mount.
RUN userdel --remove ubuntu \
    && useradd --create-home --uid 1000 --shell /bin/bash dev \
    && install -d -o dev -g dev /home/dev/.m2

# The base image points it at /root/.m2.
ENV MAVEN_CONFIG=/home/dev/.m2

USER dev
