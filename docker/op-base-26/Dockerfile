ARG OP_BASE_PREFIX
FROM ${OP_BASE_PREFIX}base-ubuntu-26

ENV DEBIAN_FRONTEND=noninteractive

COPY files/dpkg-disable-recommended /etc/apt/apt.conf.d/dpkg-disable-recommended

RUN apt-get install -y -q \
		build-essential \
		chrpath \
		clang-format-22 \
		clang-22 \
		clang-tools-22 \
		cmake \
		cpio \
		curl \
		debianutils \
		diffstat \
		file \
		gawk \
		gcc \
		git \
		git-lfs \
		iputils-ping \
		jq \
		less \
		libacl1 \
		libegl1-mesa-dev \
		libncurses-dev \
		libsdl1.2-dev \
		locales \
		mesa-common-dev \
		neovim \
		python-is-python3 \
		python3 \
		python3-clang-22 \
		python3-git \
		python3-jinja2 \
		python3-mypy \
		python3-pexpect \
		python3-pip \
		python3-subunit \
		python3-venv \
		socat \
		ssh \
		sudo \
		texinfo \
		tmux \
		unzip \
		wget \
		xz-utils \
		zstd

RUN apt-get remove -y -q --purge \
		sudo-rs

ENV LANG='en_US.UTF-8' LANGUAGE='en_US:en' LC_ALL='en_US.UTF-8'
RUN locale-gen en_US.UTF-8

COPY files/sudoers-nopasswd /etc/sudoers.d/sudoers-nopasswd

RUN userdel --remove ubuntu

# The builder account is created with an explicit UID and GID rather than
# relying on the userdel above having just freed 1000. op-entrypoint(8) remaps
# it at run time to match the invoking host user, so these values only decide
# the identity baked into the image.
ARG BUILDER_UID=1000
ARG BUILDER_GID=1000

RUN groupadd --gid ${BUILDER_GID} builder && \
	useradd --uid ${BUILDER_UID} --gid ${BUILDER_GID} \
		--create-home --shell /bin/bash builder && \
	gpasswd -a builder sudo

# hide the annoying sudo banner at first login which will be almost all time in docker
RUN touch /home/builder/.sudo_as_admin_successful

# tmux system global config file
COPY files/dot.tmux.conf /etc/tmux.conf

# configure git
COPY files/dot.gitconfig /etc/gitconfig

# aligns the builder account with the invoking host user, see op-entrypoint(8)
COPY --chmod=0755 files/op-entrypoint /usr/local/sbin/op-entrypoint


# keep these as last line, create the .op_version file {
ARG OP_DOCKER_NAME
ARG OP_GIT_VERSION
RUN echo "${OP_DOCKER_NAME}: ${OP_GIT_VERSION}" > /.op_version
# }
