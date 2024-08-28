#!/usr/bin/env bash

_dir="$(dirname "$(realpath -P "${BASH_SOURCE[0]}")")"

if [ $(uname) = "Darwin" ]
then
	if ! brew list --quiet | grep -q docker-desktop
	then
		brew install docker-desktop
	fi
elif [ $(uname) = "Linux" ]
then
	if ! dpkg -l | grep -q docker.io
	then
		sudo apt-get install docker.io
	fi
	if ! dpkg -l | grep -q docker-buildx
	then
		sudo apt-get install docker-buildx
	fi

	if ! id | grep -q '(docker)'
	then
		echo "add ${USER} to docker group"
		sudo gpasswd -a ${USER} docker
		echo "WARNING: relogin or restart required for the change to take effect"
	fi
else
	echo "Not yet supported..."
	exit 1
fi

if [ ! -d ${HOME}/bin ]
then
	mkdir -p ${HOME}/bin
fi

ln -svf "${_dir}/bin/claude-code-env.sh" ${HOME}/bin/claude-code-env

case "${SHELL}" in
	*zsh)
		SHELL_CONFIG="${HOME}/.zshrc"
		;;
	*bash)
		SHELL_CONFIG="${HOME}/.bashrc"
		;;
	*)
		SHELL_CONFIG="${HOME}/.profile"
		;; # Fallback
esac

if ! grep -q 'PATH.*${HOME}/bin:.*' ${SHELL_CONFIG}
then
	echo 'Adding ${HOME}/bin to PATH'
	echo 'export PATH="${HOME}/bin:${PATH}"' >> ${SHELL_CONFIG}
fi
