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

The image contains `git-lfs`, the program of git for large files, and `bwrap`,
the program of bubblewrap that starts another program without the network and
without your home directory. The page of a release offers neither of these two
programs, because other people publish them.
The entry `bwrap` in `forge.yaml` names the Debian package and its sha256.
The file `licenses/bwrap.LICENSE` holds the license and the addresses of the
source code. A new version of `bwrap` changes both files. A job may start
`bwrap` only when `container.allowUserNamespaces` in its `forge-ci.yaml`
names the job.

Each release carries `index.json`, the signed registry of engines. The
registry names the address, the kind and the checksum of every engine
program, and forge finds `forge://testenv-kind` there. The pipeline signs
the registry. The private key is in the secret that `signature.secret` in
`workspace/forge-ci.yaml` names. A release without the secret fails before
its first write. forge contains the public keys in
`pkg/engineregistry/public-keys.pem`, and the first key of this file belongs
to the private key in the secret.

Nobody keeps a copy of the private key, and GitHub never shows a secret
again. `forge-ci bootstrap` keeps the stored key. `forge-ci bootstrap --force`
writes every secret again and needs a value for the key, so never use it to
change the key.

### New key

A new key needs two releases, because an installed forge knows only the keys
of its own release.

1. Run this command with bash in any directory. The command creates the pair
   of keys, stores the private key in a new secret and writes the public key
   to `~/registry-keys/new.pem`. When GitHub refuses the secret, the command
   writes no file and you can run it again.

   ```sh
   (
     secret=FORGE_REGISTRY_KEY_ML_DSA_65
     [ ! -e ~/registry-keys ] || { echo "~/registry-keys exists, so another change of the key is not finished"; exit 1; }
     key=$(openssl genpkey -algorithm ML-DSA-65) &&
     public=$(printf '%s\n' "$key" | openssl pkey -pubout) &&
     printf '%s\n' "$key" | gh secret set "$secret" -R alexandremahdhaoui/forge-self-factory &&
     mkdir ~/registry-keys &&
     printf '%s\n' "$public" > ~/registry-keys/new.pem
   )
   ```

   Use a name for the secret that no key had before.
2. Add the new key to the end of the file with these commands in the
   repository forge. The last command prints nothing when the file is right:

   ```sh
   [ -e ~/registry-keys/old.pem ] || cp pkg/engineregistry/public-keys.pem ~/registry-keys/old.pem
   cat ~/registry-keys/old.pem ~/registry-keys/new.pem > pkg/engineregistry/public-keys.pem
   cat ~/registry-keys/old.pem ~/registry-keys/new.pem | cmp - pkg/engineregistry/public-keys.pem
   ```

   Commit the file with the new key at the end, let every repository of the
   list below use this commit, and publish a release. The old key still signs
   this release.
3. Move the new key to the top of the file with these commands. The second
   command prints nothing when the file is right:

   ```sh
   cat ~/registry-keys/new.pem ~/registry-keys/old.pem > pkg/engineregistry/public-keys.pem
   cat ~/registry-keys/new.pem ~/registry-keys/old.pem | cmp - pkg/engineregistry/public-keys.pem
   ```

   Commit the file. Let every repository of the list use this commit too.
   Write the name of the new secret to `secrets` and `signature.secret` in
   `workspace/forge-ci.yaml`. The new key signs the next release.
4. Delete the old key from the file when nobody uses a release with the old
   signature:

   ```sh
   cp ~/registry-keys/new.pem pkg/engineregistry/public-keys.pem
   cmp ~/registry-keys/new.pem pkg/engineregistry/public-keys.pem
   ```

   Commit the file. Let every repository of the list use this commit, and
   delete the old secret on GitHub. Delete the directory `~/registry-keys`,
   because step 1 of the next change creates it again.

Nobody edits the text of a key by hand. A program copies the file, and `cmp`
compares the copy with the files of the command in step 1.

The programs of these repositories contain the list of public keys, so each
step changes their `go.mod`: forge-ci, forge-factory, forge-register,
forge-dev-codegen, testenv-vm, forge-engine-container and
forge-engine-kubernetes. Run `go get github.com/alexandremahdhaoui/forge@COMMIT`
and `go mod tidy` in each of them.

Each step also changes the expected keys in the test
`TestTheKeyFileOfThisReleaseHoldsExactlyTheseKeysInThisOrder` of forge.

| Step | Expected keys |
|---|---|
| 2 | `Ed25519`, `ML-DSA-65` |
| 3 | `ML-DSA-65`, `Ed25519` |
| 4 | `ML-DSA-65` |

This table shows what happens after a mistake.

| Mistake | Result |
|---|---|
| Step 2 with the new key at the top | The test of forge fails. Without the test, the job `release` stops with `bad signature` and publishes nothing. |
| Step 2 without the new key in the file | The test of forge fails. Without the test, the programs of this release refuse the next release. |
| Step 3 with the new key at the end, or a `go.mod` with the old commit | The test of forge fails for the wrong order. In both cases the job `release` stops with `bad signature` and publishes nothing. |
| A key with a missing letter or a missing line | The tests of forge fail. Every program that reads the file stops with `damaged key`. |
| A key with one exchanged letter | No test finds this mistake, because the text is a different valid key. The job `release` of step 3 stops with `bad signature`. After you repair the key, the programs of step 2 refuse the next release. The command `cmp` in the steps finds it before the commit. |

A lost private key cannot sign the release of step 2. Run the commands of the
steps 1, 2 and 3 at once in this case, and commit only the file of step 3. An
installed forge then refuses the next release until you install the newest
forge.

### Access to the private key

The table shows who can read the private key.

| Moment | Who can read the private key |
|---|---|
| The command for the key runs | The programs of your user on your machine. The command writes the private key to no file and to no shell history. |
| The secret is stored | Nobody. GitHub shows only the name of the secret. |
| The jobs `self-reconcile`, `evaluate`, `test` and `release` run | Nobody. These jobs do not use the secret, so GitHub does not send it. |
| The job `build` signs | `openssl` and the shell in the signing step, and the runner of GitHub. The other steps do not get the secret. |
| Any time | Everybody who can push a workflow to this repository. The token `FORGE_CI_GITHUB_TOKEN` can do that. Only the jobs `self-reconcile`, `evaluate` and `release` get this token. The jobs `test` and `build` run the code of other authors and do not get the token. |

The job `build` signs its files directly after the build. The signing step
runs the image `alpine/openssl`, pinned by its digest. The programs in this
image are identical to the packages of Alpine Linux. The step signs two
files. `SHA256SUMS` contains the digest of the archive with all built files
and of the result of the job. `index.json` contains the digest of every
engine program. The job `release` runs `forge-ci verify` before it uses
a file of the job `build`, so a file that changed after the signature stops
the release. The signature does not cover the result of the job `test`.

The build and the signing step run on the same machine. A bad library in
the build can therefore change a program before the signature, and the
signature then covers the bad program. Three measures protect the key. The
build runs as an unprivileged user without access to Docker, the job stops
all processes of the build before it signs, and the build cannot change the
environment of the signing step. A library that gets root rights through a
security hole in Linux could still read the key.

The command `forge-ci apply` on your machine has no signing step, so it
never releases the toolchain. The command `forge-ci release` reads
`workspace/forge-ci.yaml` from GitHub at the commit that it releases and at
the newest commit of `main`. The newest file declares a signature for the
releases, so the command refuses this repository in every directory and at
every commit.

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
