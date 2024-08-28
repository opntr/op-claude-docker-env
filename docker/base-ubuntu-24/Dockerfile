FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update -q
RUN apt-get dist-upgrade -q -y

# keep these as last line, create the .op_version file {
ARG OP_DOCKER_NAME
ARG OP_GIT_VERSION
RUN echo "${OP_DOCKER_NAME}: ${OP_GIT_VERSION}" > /.op_version
# }
