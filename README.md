# forge-self-factory

The forge toolchain under its own factory. This repo owns the forge-self
workspace files under `workspace/`; everything a workspace needs is
generated from them.

Bootstrap from nothing:

```sh
forge clone git@github.com:alexandremahdhaoui/forge-self-factory.git
```

Members: forge, forge-ci, forge-factory, forge-register, the three spec
repos, forge-dev-codegen, forge-engine-kubernetes, forge-engine-container,
testenv-vm, forge-self-register and forge-self-state. Every member keeps
its go.mod and go.sum committed. No member declares a language, so sync generates no manifest here and the
committed files stand.

testenv-vm gets the common version of the toolchain with each release. The
old addresses with `@v0.16.0` keep working. The pipeline runs the stages of
testenv-vm that need no virtual machine. The stages `integration`,
`e2e_libvirt`, `e2e_libvirt_delete` and `e2e_boot` need libvirt and
`/dev/kvm`, so a person runs these four stages on a machine with libvirt.

Each release carries `index.json`, the signed registry of engines. The
registry names the address, the kind and the checksum of every engine
program, and forge finds `forge://testenv-kind` there. The secret
`FORGE_REGISTRY_KEY` of this repository holds the private Ed25519 key that
signs the registry. A release without the secret fails before its first
write. forge holds the public key in `pkg/engineregistry/public-keys.pem`.
Run the command with bash in the repository forge. The command creates the
pair of keys, stores the private key only as the secret and puts the public
key at the top of the file. The file stays unchanged when GitHub refuses the
secret.

```sh
(
  key=$(openssl genpkey -algorithm ed25519) &&
  printf '%s\n' "$key" | openssl pkey -pubout -out new-public-key.pem &&
  printf '%s\n' "$key" | gh secret set FORGE_REGISTRY_KEY -R alexandremahdhaoui/forge-self-factory &&
  cat pkg/engineregistry/public-keys.pem >> new-public-key.pem &&
  mv new-public-key.pem pkg/engineregistry/public-keys.pem
)
```

Commit the file. Every repository whose programs contain the list of public
keys must name this commit of forge in its `go.mod` before the next release.
`workspace/FOLLOWUP.md` names these repositories. The same command changes
the key later. The old public key stays in the file, because an older
release keeps its signature.

Nobody keeps a copy of the private key, and GitHub never shows a secret
again. A lost key therefore means a new pair of keys. Run the same command
to create the new pair. `forge-ci bootstrap` keeps the stored key.
`forge-ci bootstrap --force` writes every secret again and needs a new value
for `FORGE_REGISTRY_KEY`, so change this key only with the command above.

The table shows who can read the private key.

| Moment | Who can read the private key |
|---|---|
| The command for the key runs | The programs of your user on your machine. The key stands in no file and in no shell history. |
| The secret is stored | Nobody. GitHub shows only the name of the secret. |
| The jobs `self-reconcile`, `evaluate`, `test`, `build`, `index` and `release` run | Nobody. These jobs do not name the secret, so GitHub does not send it. |
| The job `sign` runs | `openssl`, the shell of this one step, the runner of GitHub and the two GitHub actions that move files. |
| Any time | Everybody who can push a workflow to this repository. The token `FORGE_CI_GITHUB_TOKEN` can do that, and the programs of the members can read this token in all jobs except `sign`. |

A release publishes in two steps. The stage `index` writes the registry, and
the stage `release` publishes it after the job `sign`. The command
`forge-ci apply` on your machine has no job `sign`, so it never releases the
toolchain. The command `forge-ci release` reads `workspace/forge-ci.yaml`
from GitHub at the commit that it releases and at the newest commit of
`main`. The newest file declares a signature for the releases, so the
command refuses this repository in every directory and at every commit.

The job `sign` takes the registry only from the stage `index` of the same
run, and the registry must name the revision of this run. The job cannot
notice a member that writes a wrong registry with the right revision inside
the stage `index`.

The pipeline's jobs run in the published toolchain image, resolved from
forge-self-register's `internal:ghcr.io/alexandremahdhaoui/forge` track
into the generated `.forge/toolchain-image`. The image supplies `forge`
for the first clone and nothing else the pipeline relies on: every real
step runs the four binaries built from the checked-out members, which is
the code under test. Nothing seeds from the Go module proxy - a
`go run <module>@<version>` there looked up `@latest` for deprecation and
found the tag this very run had just cut, which the sum database had not
indexed yet.

Versions come from forge-self-register's internal track, published by the
pipeline on green with the minted revision as provenance. That is what a
runnable's `factory:` pointing here buys: `forge run <module> <name>`
resolves with no version typed.
