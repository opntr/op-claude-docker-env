# Design notes

Design documents for `op-claude-docker-env`. Each note records the constraints
that shaped a decision and the alternatives that were rejected, so that a later
change can tell a deliberate choice from an accident.

| Document | Subject |
| --- | --- |
| `architecture.md` | image layering, versioning, and how a session is composed at run time |
| `uid-gid-alignment.md` | why the container account is renumbered on start rather than at build time |
| `security-model.md` | what a session can reach, what it cannot, and the trade-offs that were accepted |

Operational documentation belongs in the manuals under `man/`, and usage in the
top level `README.md`. These notes cover rationale only.
