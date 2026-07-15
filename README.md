# smolvm rejects a named `config.User` — "invalid USERSPEC specified"

## Summary

Starting in **smolvm 1.6.0**, booting an OCI image whose `config.User` (i.e. the last
`USER` instruction in the Dockerfile) is a **name** fails at start with:

```
Starting ephemeral machine (vm-xxxx)...
invalid USERSPEC specified
```

smolvm appears to parse the image's `config.User` as a **numeric uid** and does not resolve
a name via the guest's `/etc/passwd`. Any name is rejected — including the completely normal
`USER node`, `USER app`, or even `USER root`. Only a numeric value (`USER 0`, `USER 65534`, …)
boots.

This is a regression: on **smolvm 1.5.2** the same images boot (that version effectively
ignored `config.User` and ran the workload as root).

Because `USER <name>` is extremely common in real images, this breaks a lot of otherwise
valid OCI images on smolvm ≥ 1.6.

## Environment

- smolvm 1.6.0 (libkrun, Linux/KVM)
- Reproduced on x86_64 Linux

## Reproduce

Needs `docker` (to build + `docker save` two tiny images) and `smolvm` on `PATH`:

```bash
./repro.sh
```

It builds two ~identical alpine images and boots each with smolvm:

| Image | Dockerfile | `config.User` | Result |
|---|---|---|---|
| `named-user`  | `Dockerfile.name` | `nobody` (a name) | **fails** — `invalid USERSPEC specified` |
| `numeric-uid` | `Dockerfile.uid`  | `65534` (nobody's uid) | boots |

`nobody` is a real account in the image (uid 65534), so this is **not** a missing-user
problem — the two cases are the same account, and the only difference is name vs number.

### The two images

`Dockerfile.name`:
```dockerfile
FROM alpine:3
USER nobody
CMD ["true"]
```

`Dockerfile.uid`:
```dockerfile
FROM alpine:3
USER 65534
CMD ["true"]
```

## Expected vs actual

- **Expected:** both boot (smolvm resolves `config.User` the way container runtimes do —
  name → uid via the guest passwd, or at least accepts a valid name).
- **Actual:** the named one fails with `invalid USERSPEC specified`; only the numeric one boots.

That `root` (a name) fails identically to `nobody`, while `0` works, indicates smolvm is not
doing name→uid resolution at all — it wants digits in that field.

## Workaround

Make the last `USER` in the Dockerfile numeric, e.g. add `USER 0` just before the
`ENTRYPOINT`/`CMD`. Earlier `RUN` steps are unaffected by a later `USER`, so a build that
relies on `USER node` for file ownership can keep it and simply append `USER 0` at the end
to set a numeric `config.User` for boot.
