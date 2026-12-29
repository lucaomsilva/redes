# redes

A reliable data transfer protocol (RDT) in C over UDP sockets. A client sends a
file and a server receives it. Course work of Redes de Computadores (UNIFESP).

## Structure

| Folder | Content |
|---|---|
| `src/` | `client.c` and `server.c`, the application |
| `src/rdt/` | The protocol: `rdt_send()`, `rdt_recv()` and their helper functions |
| `tests/data/` | The default file of a transfer |
| `ci/` | The image with the build and lint tools |
| `docs/assignment/` | The text of the assignment and the notes of the professor |
| `build/` | Generated: programs, logs and the received file. Not in Git |

## Build and run

You need `gcc` and `make`. `make` with no target shows all the commands.

```sh
make build
make run-server PORT=8080                                       # terminal 1
make run-client IP=127.0.0.1 PORT=8080 FILE=tests/data/sent.txt # terminal 2
make check-transfer
```

The server does not stop at the end of a transfer. Stop it with Ctrl+C.
Start it again before the next transfer. It writes `build/run/received.txt` and
`build/run/server.log`.

## Container

You need only `make` and docker or podman. A rootless engine is sufficient.

```sh
make docker-image
make docker-build         # output in build/container/
make docker-lint
make docker-check-format
```

`make docker-shell` opens a shell in the container. If docker and podman are
installed, docker is the default. To use podman, add `ENGINE=podman`.
`docker-format` changes the files. `FILES="src/client.c"` selects the files.
