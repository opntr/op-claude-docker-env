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

RUN useradd  --create-home --shell /bin/bash builder
RUN gpasswd -a builder sudo

# hide the annoying sudo banner at first login which will be almost all time in docker
RUN touch /home/builder/.sudo_as_admin_successful

# tmux system global config file
COPY files/dot.tmux.conf /etc/tmux.conf

# configure git
COPY files/dot.gitconfig /etc/gitconfig


# keep these as last line, create the .op_version file {
ARG OP_DOCKER_NAME
ARG OP_GIT_VERSION
RUN echo "${OP_DOCKER_NAME}: ${OP_GIT_VERSION}" > /.op_version
# }
