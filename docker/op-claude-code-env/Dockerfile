ARG OP_BASE_PREFIX
FROM ${OP_BASE_PREFIX}op-base-24

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get install -y -q \
		hunspell \
		hunspell-en-us \
		hunspell-hu \
		squashfs-tools-ng

USER builder

# install claude
RUN curl -fsSL https://claude.ai/install.sh | bash

USER root
RUN echo 'export PATH="$HOME/.local/bin:$PATH"' >> /etc/bash.bashrc

# keep these as last line, append to .op_version {
ARG OP_DOCKER_NAME
ARG OP_GIT_VERSION
RUN echo "${OP_DOCKER_NAME}: ${OP_GIT_VERSION}" >> /.op_claude_code_env_version
# }

USER builder

WORKDIR /work

