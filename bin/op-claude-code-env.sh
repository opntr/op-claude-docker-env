#!/usr/bin/env bash

_dir="$(dirname $(realpath ${BASH_SOURCE[0]}))"
source ${_dir}/common.sh

if ! check_swap_is_large_enough
then
	echo "Increase your swap size!"
	exit 1
fi

if check_laptop_mode
then
	NICE=19
else
	NICE=5
fi

_git_root=$(git_top_level_directory)

# Only Linux needs the container account aligned with the invoking user. There
# the bind mount is a real mount in the same user namespace and the numeric IDs
# govern directly. Docker Desktop on macOS shares host paths through a
# translation layer that synthesises ownership to match the accessing process,
# so passing an identity there changes nothing except to leave the session with
# a misleading group name. See design/uid-gid-alignment.md.
_identity=()

if host_is_linux
then
	_identity=(--env HOST_UID=$(id -u) --env HOST_GID=$(id -g))
fi

if [ ! -e ${_git_root}/.git ]
then
	echo "WTF!?"
	echo "${PWD} is not a git repository"
	exit 1
fi

# stash dir
mkdir -p ${HOME}/tmp/stash

# persistent config
mkdir -p ${HOME}/.config/claude-code-env
mkdir -p ${HOME}/.config/claude-code-env/dot.builder.claude
mkdir -p ${HOME}/.config/claude-code-env/dot.builder.config
touch ${HOME}/.config/claude-code-env/dot.builder.claude.json

mkdir -p ${HOME}/.config/claude-code-env/dot.root.claude
mkdir -p ${HOME}/.config/claude-code-env/dot.root.config
touch ${HOME}/.config/claude-code-env/dot.root.claude.json

nice -n ${NICE} docker run \
	--rm \
	--interactive \
	--tty \
	"${_identity[@]}" \
	--volume ${_git_root}:/work \
	--volume ${HOME}/tmp/stash:/stash \
	--volume ${HOME}/.config/claude-code-env/dot.builder.config:/home/builder/.config \
	--volume ${HOME}/.config/claude-code-env/dot.builder.claude:/home/builder/.claude \
	--volume ${HOME}/.config/claude-code-env/dot.builder.claude.json:/home/builder/.claude.json \
	--volume ${HOME}/.config/claude-code-env/dot.root.config:/root/.config \
	--volume ${HOME}/.config/claude-code-env/dot.root.claude:/root/.claude \
	--volume ${HOME}/.config/claude-code-env/dot.root.claude.json:/root/.claude.json \
	development/op-claude-code-env \
	/bin/bash
