#!/usr/bin/env bash

_dir="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"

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

# Drop the link left by earlier versions, which installed the wrapper under a
# different name. Only a symlink still pointing at this checkout is removed.
_legacy="${HOME}/bin/claude-code-env"

if [ -L "${_legacy}" ] && [ "$(readlink "${_legacy}")" = "${_dir}/bin/claude-code-env.sh" ]
then
	echo "Removing the obsolete ${_legacy}"
	rm -f "${_legacy}"
fi

_legacy_man="${HOME}/.local/share/man/man1/claude-code-env.1"

if [ -L "${_legacy_man}" ] && [ "$(readlink "${_legacy_man}")" = "${_dir}/man/man1/claude-code-env.1" ]
then
	echo "Removing the obsolete ${_legacy_man}"
	rm -f "${_legacy_man}"
fi

ln -svf "${_dir}/bin/op-claude-code-env.sh" ${HOME}/bin/op-claude-code-env

_mandir="${HOME}/.local/share/man"

for _section in 1 8
do
	if [ ! -d ${_mandir}/man${_section} ]
	then
		mkdir -p ${_mandir}/man${_section}
	fi

	for _page in "${_dir}"/man/man${_section}/*.${_section}
	do
		ln -svf "${_page}" "${_mandir}/man${_section}/$(basename "${_page}")"
	done
done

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

# A trailing colon is deliberate: it tells man to append the system manual
# path rather than replacing it.
if ! grep -q 'MANPATH.*${HOME}/.local/share/man' ${SHELL_CONFIG}
then
	echo "Adding ${HOME}/.local/share/man to MANPATH"
	echo 'export MANPATH="${HOME}/.local/share/man:${MANPATH}"' >> ${SHELL_CONFIG}
fi
