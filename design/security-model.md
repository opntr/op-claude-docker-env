# Security model

## Assumptions

The agent running inside the container is untrusted. It processes content from
the repository, from the network, and from whatever the user pastes into it,
any of which can carry instructions the user did not intend. The host user is
trusted, and the host itself is trusted.

The goal is containment of a session that has been subverted, not defence
against a hostile host or a hostile container runtime.

## What a session can reach

- The repository bound at `/work`, read and write, including its git history.
- `/stash`, shared with every other session.
- Its own persisted configuration under `~/.config/op-claude-code-env`, including
  `~/.claude.json`, which holds credentials.
- The network, without restriction.
- Root inside the container, through passwordless `sudo`.

## What a session cannot reach

- The container runtime socket. It is not mounted. This is the single most
  consequential decision in the design: a mounted socket would let a session
  start a further container with any host path bound into it, which is a
  complete escape. Nothing in this project needs it.
- Any host path other than those listed above.
- Any repository other than the one the session was started from.
- The host user's SSH agent, which is not forwarded.

## Accepted trade-offs

**Passwordless `sudo` inside the container.** A subverted session has full
control of the container. This was accepted because the container is disposable
and holds nothing that root inside it can reach and the session could not, and
because the alternative — an agent that cannot install a package while
debugging a build — defeats the purpose of the environment. The containment
boundary is the container, not the account inside it.

**Write access to the bound repository, including history.** Unavoidable: the
agent exists to modify the repository. The mitigation is procedural rather than
technical, and it is the reason for the standing rule that this project never
pushes. History leaving the machine stays a decision the user makes, by hand,
after looking at what changed.

**Credentials reachable from the session.** `~/.claude.json` must be readable
by the process that uses it. Nothing in the current design prevents anything
else in the session from reading it too.

**Unrestricted network access.** The agent needs the network for its own API
and for package installation. A default-deny egress policy with an allowlist
would be a genuine improvement and is not implemented.

**Membership of the `docker` group on the host.** `install.sh` adds the
invoking user to it. On the host this is equivalent to root, because a member
can start a container with any path bound into it. This is inherent to using a
privileged container daemon rather than a rootless one, and it is a property of
the *user's* account, not of the container: it does not widen what a session
can reach. It is recorded here because it is a deliberate trade-off that
`install.sh` makes on the user's behalf, and users should know it was made.

## Identity and privilege at run time

The container starts as root so that `op-entrypoint(8)` can renumber the
session account, then drops privileges with `setpriv` before executing
anything. No session runs as root. The entrypoint refuses to map the account
onto UID or GID 0 even when asked.

Starting as root is not a reduction in privilege relative to the previous
design, in which the container started as `builder` with passwordless `sudo`
already configured. See `uid-gid-alignment.md`.

## Known weaknesses

- The container runs with the default seccomp and capability sets. Dropping
  capabilities the session does not need would cost nothing.
- There is no `--init`, so nothing reaps orphaned processes inside the
  container.
- The agent is fetched over the network during the image build with no version
  pin and no checksum, and the result is then frozen by the layer cache. What
  is installed is whatever was current when that layer was first built, and
  `/.op_version` does not record it.
- The `/root/*` bind mounts exist for a session that escalates. They persist
  root's state across sessions, which is state the disposable-container model
  otherwise avoids.
