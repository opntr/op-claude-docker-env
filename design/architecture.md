# Architecture

## Purpose

Give an agent a working environment that is fully provisioned and reproducible,
while confining it to exactly one repository and a small, explicit set of
persisted paths.

Two properties drive most of the design. The environment must be disposable, so
that a session cannot accumulate state that later sessions silently depend on.
And it must be reproducible, so that two developers debugging the same problem
are running the same toolchain.

## Image layering

Three images, each building on the previous one:

    ubuntu:26.04
      -> base-ubuntu-26        distribution base, fully updated
        -> op-base-26          toolchain, locale, accounts, entrypoint
          -> op-claude-code-env  Claude Code and its dependencies

The split is by rate of change, not by subject. `base-ubuntu-26` changes when
the distribution does. `op-base-26` changes when the toolchain does, and it is
the layer intended to be shared with environments other than this one.
`op-claude-code-env` changes whenever the agent is updated, which is by far the
most frequent, and it is therefore the thinnest and cheapest layer to rebuild.

A single Dockerfile would rebuild the entire toolchain on every agent update. A
finer split would multiply the number of images without separating anything
that actually changes at a different rate.

### Parameterisation

Each image is built through `docker/mk/op.docker.mk`, a shared helper carried
as a submodule. It supplies three build arguments:

- `OP_BASE_PREFIX` — registry prefix, so a dependent image resolves its parent
  either locally or from the registry without editing the Dockerfile;
- `OP_DOCKER_NAME` — the image name, taken from the directory name;
- `OP_GIT_VERSION` — `git describe --always --tag --long --dirty`.

The last two are appended to `/.op_version` as the final instruction of every
Dockerfile, so a running container can report the provenance of each layer it
is composed of. That the stamp is written last is what makes it meaningful: it
cannot be satisfied from cache unless everything above it was too.

The stamp records the state of *this* repository, not of the software installed
inside the image. Claude Code itself is fetched from the network during the
build and is not pinned, so `/.op_version` does not identify the agent version.
That is a known gap.

## Run time composition

`bin/op-claude-code-env.sh` composes a session from four things:

1. the image;
2. the repository, discovered with `git rev-parse --show-toplevel` and bound at
   `/work`;
3. the persisted per-user state under `~/.config/op-claude-code-env`, bound onto
   the account's home directory;
4. the identity of the invoking user, passed as `HOST_UID` and `HOST_GID`.

The container is started with `--rm`. State that survives a session does so
because it was explicitly bound, never because the container was kept.

Binding the repository root rather than the current directory is deliberate:
the agent needs the whole working tree and the `.git` directory to be useful,
and binding a subdirectory would leave it with a repository it cannot query.

### Preflight checks

`bin/common.sh` holds checks that belong to the host rather than to the
container, and that are therefore impossible to perform from inside it:

- **Swap sizing.** A build that overcommits on a host without swap is killed by
  the out of memory killer instead of being paged out, losing the session. The
  check requires swap to be at least the size of physical memory.
- **Laptop mode.** `/proc/sys/vm/laptop_mode` is used as a proxy for running on
  battery, and selects a lower scheduling priority.

The laptop mode check is currently ineffective. The priority is applied to the
container client, but the workload is started by the container daemon and
inherits the daemon's priority. Container CPU shares are the correct mechanism
and the check should be rewired onto them.

## Rejected alternatives

**A virtual machine per session.** Stronger isolation, but the boot cost and
the disk footprint per session are both an order of magnitude larger, and
sharing a working tree with the host becomes a filesystem protocol problem
rather than a bind mount.

**Running the agent directly on the host under a dedicated account.** Cheapest,
and it removes the identity alignment problem entirely, but it gives up
reproducibility of the toolchain and confines nothing: an agent under a
separate account can still read most of the host.

**Keeping the container between sessions.** Would avoid re-creating state, but
it is precisely the accumulation of undeclared state that the design is trying
to prevent. Anything worth keeping is worth binding explicitly.
