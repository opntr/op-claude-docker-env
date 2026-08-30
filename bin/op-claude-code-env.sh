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

_config="${HOME}/.config/op-claude-code-env"
_legacy_config="${HOME}/.config/claude-code-env"

# Carry over the state directory left by earlier versions, which used a
# different name. It holds credentials and the agent's memory, so it is moved
# rather than recreated. The move is attempted only when the new location does
# not exist, so nothing is ever merged over or overwritten.
if [ -d "${_legacy_config}" ] && [ ! -e "${_config}" ]
then
	echo "Migrating ${_legacy_config} to ${_config}"
	mv "${_legacy_config}" "${_config}"
fi

# persistent config
mkdir -p "${_config}"
mkdir -p "${_config}/dot.builder.claude"
mkdir -p "${_config}/dot.builder.config"
touch "${_config}/dot.builder.claude.json"

mkdir -p "${_config}/dot.root.claude"
mkdir -p "${_config}/dot.root.config"
touch "${_config}/dot.root.claude.json"

nice -n ${NICE} docker run \
	--rm \
	--interactive \
	--tty \
	"${_identity[@]}" \
	--volume ${_git_root}:/work \
	--volume ${HOME}/tmp/stash:/stash \
	--volume "${_config}/dot.builder.config":/home/builder/.config \
	--volume "${_config}/dot.builder.claude":/home/builder/.claude \
	--volume "${_config}/dot.builder.claude.json":/home/builder/.claude.json \
	--volume "${_config}/dot.root.config":/root/.config \
	--volume "${_config}/dot.root.claude":/root/.claude \
	--volume "${_config}/dot.root.claude.json":/root/.claude.json \
	development/op-claude-code-env \
	/bin/bash
