# User and group alignment

## Problem

A bind mount does not translate ownership. The kernel presents the same numeric
user and group IDs on both sides, and the two namespaces interpret them with
their own passwd databases.

The images create a `builder` account for the session. Originally it received
whatever ID `useradd` picked, which landed on 1000 only because the `userdel`
of the distribution's own `ubuntu` account immediately above it had just freed
that ID. On a host whose user is also 1000 everything appeared to work. On any
other host the session either could not write to `/work` at all, or wrote files
that the host user did not own and could not remove without escalating.

That the correct behaviour depended on the ordering of two unrelated
instructions in a Dockerfile is itself the deeper defect. The identity is now
set explicitly, with `BUILDER_UID` and `BUILDER_GID` build arguments.

## Constraints

1. One image must serve every developer. `docker/mk/op.docker.mk` supports
   pushing to a shared registry, and an image whose account identity was baked
   in at build time would be correct only on the machine that built it.
2. The session must have a real passwd entry. `$HOME`, the shell prompt, the
   `sudo` group membership and anything that calls `getpwuid` all depend on the
   running UID resolving to a name.
3. The alignment must not rewrite ownership on the host. The bind mounts are
   host directories; a careless recursive `chown` would alter files outside the
   container.
4. No session may run as root.

## Decision

The image bakes a fixed identity, defaulting to 1000. On start,
`op-entrypoint(8)` runs as root, renumbers `builder` onto the `HOST_UID` and
`HOST_GID` supplied by the wrapper, repairs ownership, and drops privileges
with `setpriv` before executing the command.

This satisfies every constraint: one image works everywhere (1), the passwd
entry is rewritten rather than bypassed (2), the ownership repair is bounded as
described below (3), and privileges are dropped before the session begins (4).

### Bounding the ownership repair

The paths the image created under `/home/builder` still carry the old identity
after renumbering and must be repaired. The home directory also contains the
bind mounts for `~/.claude`, `~/.claude.json` and `~/.config`, which must not
be touched.

The repair therefore walks the home directory with `find -xdev`, which stops at
every mount point, and restricts itself to files owned by the identity being
replaced. Either restriction alone would be sufficient in practice; both are
applied because the failure mode is silent corruption of host file ownership.

The bind mounts themselves need no repair. They arrive owned by the host user,
which is exactly the identity the account is being moved to.

`/work` and `/stash` are adopted only when they are still owned by root, which
is the case only when no bind mount supplied them — for example under
`make run`. A bind-mounted `/work` already has the right owner and is left
alone.

### Collisions

Two collisions are possible and both are handled rather than ignored.

A target group ID that already belongs to a distribution group is *adopted* as
the account's primary group instead of being renumbered. Renumbering it would
break every package that references that group by ID. The case that motivated
it is a host whose users have a low primary group: macOS gives them `staff`,
ID 20, which collides with `dialout` on Debian derivatives. The wrapper no
longer supplies an identity on macOS, for the reasons below, so that particular
host no longer reaches this branch. The branch is kept because the collision is
a property of the target ID, not of macOS, and any host with a low primary
group reaches it.

The group label this produces is cosmetic. A session that adopts a group
reports, for example, `uid=501(builder) gid=20(dialout)` inside the container
where the host reports `op staff`: the same numbers, resolved against two
different name databases. Only the numbers govern the bind mount.

Removing the label would mean mutating a distribution group at run time, which
is what the adoption branch exists to avoid. The cost was measured rather than
assumed. Nothing on disk in the image is group `dialout`, and no serial device
is exposed to the container, so the group grants nothing; but the name is
referenced by `/usr/lib/sysusers.d/basic.conf` and by `base-passwd`, whose
`group.master` pins it to GID 20. Either displacing `dialout` to a free GID or
renaming it would leave the group database disagreeing with the package that
owns it, in exchange for a tidier `ls`. That trade was declined.

A target user ID that is already taken inside the image cannot be used. The
account keeps its existing ID and the entrypoint warns, because silently
running as the wrong account is worse than a session with an unwritable `/work`
and a clear explanation.

Mapping onto UID or GID 0 is refused outright. The account is expected to reach
root through `sudo`, not to start there.

## Why the mapping is gated on Linux

The alignment is applied only when the host is Linux. There the bind mount is a
real mount in the same user namespace, nothing translates, and a mismatch
produces either an unwritable `/work` or files the host user does not own. That
is the defect this design exists to fix.

On macOS it is redundant. Docker Desktop runs the container inside a Linux VM
and shares host paths through a translation layer, currently VirtioFS, which
synthesises ownership to match whatever process is accessing the file rather
than passing numeric IDs across the boundary.

Measured on the same file from both sides, with the container running as 1000
and the host account being 501:20:

    container:  1000:1000  /work/README.md
    host:       501:20     README.md          (op staff)

The file was written from inside the container as UID 1000 and arrived on the
host owned by the host user. Both directions are translated, so `/work` is
writable on macOS with or without the alignment.

Applying it there is therefore not merely unnecessary but actively worse. It
buys nothing, and it leaves the session with a primary group named after
whichever distribution group happens to occupy the host's GID: `dialout` for
macOS's `staff` at 20. The label is misleading and appears on every `ls`.

### The risk this accepts

Correctness on macOS now rests on Docker Desktop's translation behaviour, which
is an implementation detail. It has changed implementation three times, through
osxfs and gRPC-FUSE to VirtioFS, and the file sharing backend is selectable in
its settings. If a future version stopped translating, macOS sessions would
silently return to the original defect.

That risk was accepted because the failure is visible rather than silent in
practice — an unwritable `/work` is noticed immediately — and because the
recovery is one line: the entrypoint remains in the image and honours
`HOST_UID` and `HOST_GID` on any platform, so restoring the behaviour means
removing the guard in the wrapper, not rebuilding anything.

## Rejected alternatives

**Build arguments alone.** Pass `--build-arg BUILDER_UID=$(id -u)` at build
time. Simplest to implement, and it needs no privileged code at run time. It
was rejected because it makes every image specific to the machine that built
it, which defeats the registry, and because it requires a new hook in the
`docker/mk` submodule, spreading a local concern into a shared helper.

**`docker run --user "$(id -u):$(id -g)"`.** No privileged code at all, and no
image change. Rejected because the resulting UID has no passwd entry: `$HOME`
is unset or wrong, `sudo` does not work, and tools that resolve the current
user fail. Mounting the host `/etc/passwd` read-only patches this but couples
the container to the host's account database.

**User namespace remapping in the daemon.** Correct in principle and it solves
the problem for every container on the host. Rejected as out of proportion: it
is host-wide configuration that this project cannot install on a developer's
machine as a side effect of `install.sh`.

**Making the repository world-writable.** Rejected without much thought.

## Verified behaviour

Both branches were confirmed on a macOS host while the mapping was still
applied there, which is the configuration that exercises them at once. Before:

    uid=1000(builder) gid=1000(builder) groups=1000(builder),27(sudo)

After:

    uid=501(builder) gid=20(dialout) groups=20(dialout),27(sudo)

The host account is `uid=501(op) gid=20(staff)`. UID 501 was free inside the
image and was renumbered directly. GID 20 collided and was adopted. Files under
`/work` read as `builder dialout` in the container and `op staff` on the host,
which is the same numeric ownership seen through two name databases.

Without the adoption branch this host would not have produced a degraded
session but no session at all: `groupmod --gid 20 builder` exits 4 with
`GID '20' already exists`, and the entrypoint runs under `set -eu`.

That observation is what led to the gate. The mapping worked, and the working
result was worse than not applying it. A macOS session now runs unaligned as
`uid=1000(builder) gid=1000(builder)`, and the entrypoint's no-remap path was
verified to drop privileges correctly with no identity supplied.

## Consequences

The container now starts as root, where previously it started as `builder`.
This is a real change and worth being explicit about, but it is not a
meaningful reduction in privilege: the session already had passwordless `sudo`,
so root inside the container was always one command away. The entrypoint drops
privileges before any session code runs, and refuses to hand the session UID 0.

The entrypoint is a hard dependency of the image. An image built without it, or
run with `--entrypoint` overridden, silently loses the alignment.
