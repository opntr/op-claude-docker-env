# op-claude-docker-env

A containerised environment for running Claude Code against a single git
repository, together with the layered Docker images it is built from.

The agent runs inside the container as an unprivileged account. The only host
paths it can reach are the repository it was started from, a shared scratch
directory, and its own persisted configuration. The container runtime socket is
deliberately not mounted, so a session cannot reach the host daemon.

## Layout

    bin/                    host side wrapper scripts
      op-claude-code-env.sh starts a session against the current repository
      common.sh             host preflight checks shared by the wrappers
    docker/                 image definitions, built bottom up
      base-ubuntu-26/       ubuntu:26.04 brought fully up to date
      op-base-26/           toolchain, locale, the builder account, entrypoint
      op-claude-code-env/   Claude Code itself
      mk/                   shared make helper, a git submodule
      op.settings.mk        registry selection
    man/                    manuals for the wrapper and the entrypoint
    design/                 architecture and design notes
    install.sh              host installation

## Requirements

A Linux or macOS host with Docker and buildx. `install.sh` installs both if
they are missing.

## Installation

The make helper in `docker/mk` is a submodule, and every image `Makefile`
consists of nothing but an `include` of it. Clone recursively, or the build
will fail immediately:

    git clone --recursive git@github.com:opntr/op-claude-docker-env.git
    cd op-claude-docker-env
    ./install.sh

An existing clone can be repaired with `git submodule update --init`.

`install.sh` installs the container runtime, adds the invoking user to the
`docker` group, links `bin/op-claude-code-env.sh` into `${HOME}/bin`, links the
manuals into `${HOME}/.local/share/man`, and extends `PATH` and `MANPATH` in
the shell startup file. Adding a user to the `docker` group is equivalent to
granting that user root on the host; see [Security model](#security-model).

Log out and back in for the group change to take effect.

## Building

    make -C docker

The images layer on one another, so they must be built in the order listed in
`docker/Makefile`. Build them serially: there is no declared dependency between
the subdirectories, so `make -j` will build all three at once and the dependent
images will pick up a stale base.

A single image can be rebuilt from its own directory:

    make -C docker/op-claude-code-env
    make -C docker/op-claude-code-env force-build   # ignore the layer cache

Every image records its origin in `/.op_version`, one line per layer, holding
the image name and the `git describe` output of the tree it was built from.

## Usage

From anywhere inside a git working tree:

    op-claude-code-env

The wrapper binds the top level of that working tree at `/work` and starts an
interactive shell. It refuses to start outside a git repository, and on Linux
it refuses to start when configured swap is smaller than physical memory.

See `man op-claude-code-env` and `man 8 op-entrypoint` for the full description.

## Persisted state

Everything the session should keep across runs lives under `${HOME}` on the
host and is bound into the container:

| Host | Container | Contents |
| --- | --- | --- |
| `~/tmp/stash` | `/stash` | scratch space shared across sessions |
| `~/.config/op-claude-code-env/dot.builder.claude` | `/home/builder/.claude` | agent configuration and memory |
| `~/.config/op-claude-code-env/dot.builder.claude.json` | `/home/builder/.claude.json` | credentials |
| `~/.config/op-claude-code-env/dot.builder.config` | `/home/builder/.config` | XDG configuration |
| `~/.config/op-claude-code-env/dot.root.*` | `/root/...` | the equivalents for the container root account |

A state directory left by an earlier version under `~/.config/claude-code-env`
is moved to the current path on the next run. The move happens only when the
current path does not already exist, so nothing is merged or overwritten; if
both are present, the older one is left alone and can be removed by hand.

The container itself is started with `--rm`. Anything written outside `/work`,
`/stash` and the paths above is discarded when the session ends.

## User and group alignment

A bind mount carries numeric ownership from the host into the container
unchanged. If the account inside the container does not share the host user's
IDs, the session either cannot write to `/work` or leaves behind files the host
user does not own.

The image bakes a fixed identity into the `builder` account, overridable at
build time with the `BUILDER_UID` and `BUILDER_GID` build arguments. On start,
`op-entrypoint` renumbers that account to the `HOST_UID` and `HOST_GID` the
wrapper passes in, repairs the ownership of the paths the image created, and
drops privileges before running the session. Remapping at run time rather than
at build time keeps one image valid for every developer, which matters because
these images are pushed to a shared registry.

The wrapper supplies that identity **only on Linux hosts**, because only there
does the bind mount pass numeric ownership through unchanged. Docker Desktop on
macOS shares host paths through a translation layer that synthesises ownership
to match the process accessing the file, in both directions, so the alignment
is redundant there and would only leave the session with a primary group named
after whichever distribution group occupies the host's GID. A macOS session
runs as the account baked into the image.

See `design/uid-gid-alignment.md` for the rationale and the rejected
alternatives.

## Security model

The design assumes the agent inside the container is untrusted, and that the
host user is not.

What a session can reach:

- the repository bound at `/work`, read and write;
- `/stash` and its own configuration under `~/.config/op-claude-code-env`;
- the network, without restriction;
- root inside the container, through passwordless `sudo`.

What it cannot reach:

- the container runtime socket, which is not mounted, so it cannot start
  further containers or escape to the host daemon;
- any other path on the host;
- any other repository.

Two consequences are worth stating plainly. Passwordless `sudo` inside the
container means a session that is compromised, whether by a prompt injection or
otherwise, has full control of the container and full write access to the bound
repository, including its git history. And `~/.claude.json` holds credentials,
so it is reachable by anything running in the session.

Separately, `install.sh` adds the invoking user to the `docker` group. On the
host, membership of that group is equivalent to root, because it allows
starting a container that mounts any path. This is inherent to using a
privileged container daemon and is not specific to this project, but it is a
deliberate trade-off rather than an oversight.

See `design/security-model.md` for the full discussion.

## Manuals

    man op-claude-code-env
    man 8 op-entrypoint

## Known issues

- `docker/op.settings.mk` selects the registry with
  `$(filter %example-domain%,...)`. A `filter` pattern accepts at most one `%`,
  so the second one is matched literally and the pattern can never match a real
  hostname. `$(findstring ...)` is the correct function here. The effect is
  that `OP_DOCKER_REGISTRY` is always `development` and the registry path is
  never taken.
- `bin/op-claude-code-env.sh` compiles the image name in rather than deriving it
  from `docker/op.settings.mk`, and applies its laptop mode scheduling priority
  to the container client, where it has no effect on the workload.
- The image installs `clang-22` and friends without registering
  `update-alternatives` entries, so `cc` and `clang` still resolve to GCC.
