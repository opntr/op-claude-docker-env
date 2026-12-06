ARG OP_BASE_PREFIX
FROM ${OP_BASE_PREFIX}op-base-26

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get install -y -q \
		hunspell \
		hunspell-en-us \
		hunspell-hu \
		libclang-rt-22-dev \
		libncurses-dev \
		ninja-build \
		openjdk-21-jdk \
		pkg-config \
		squashfs-tools-ng

USER builder

# install claude
RUN curl -fsSL https://claude.ai/install.sh | bash

USER root
RUN echo 'export PATH="$HOME/.local/bin:$PATH"' >> /etc/bash.bashrc

# keep these as last line, append to .op_version {
ARG OP_DOCKER_NAME
ARG OP_GIT_VERSION
RUN echo "${OP_DOCKER_NAME}: ${OP_GIT_VERSION}" >> /.op_version
# }

# The image starts as root so that op-entrypoint(8) can renumber the builder
# account to match the invoking host user. The entrypoint drops privileges to
# builder before executing the command, so no session runs as root.
USER root

WORKDIR /work

# prevent Claude Code from seizing the cursor
ENV CLAUDE_CODE_DISABLE_MOUSE=1

ENTRYPOINT ["/usr/local/sbin/op-entrypoint"]
CMD ["/bin/bash"]

