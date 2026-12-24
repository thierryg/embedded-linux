# Dockerfile - the tools needed to build and check the gateway example, no more.
# gcc and the headers compile pylibfdt, a dependency of dtschema.
# "make docker" in labs/14-device-tree builds this image and runs the scripts.
FROM debian:trixie-slim
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
        bsdextrautils ca-certificates cpp curl device-tree-compiler gcc \
        libc6-dev python3-dev python3-venv xz-utils \
 && rm -rf /var/lib/apt/lists/* \
 && python3 -m venv /opt/dtschema \
 && /opt/dtschema/bin/pip install --no-cache-dir dtschema==2026.12
ENV PATH=/opt/dtschema/bin:$PATH LAB_WORK=/work
WORKDIR /book
# The files of the lab arrive on the standard input.
CMD ["sh", "-ec", "tar -x; cd labs/14-device-tree/gateway; ./build.sh; ./mistakes.sh; ./blob.sh"]
