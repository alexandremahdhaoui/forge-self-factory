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
the registry. The private key is in the secret that
`signature.registrySigningKeySecret` in `workspace/forge-ci.yaml` names. A
release without the secret fails before its first write. forge contains the public keys in
`pkg/engineregistry/public-keys.pem`, and the first key of this file belongs
to the private key in the secret.

GitHub never shows a secret again. The owner of this repository keeps a copy of
`FORGE_IMAGE_KEY` and `FORGE_REGISTRY_KEY_ML_DSA_65` in a password manager.
Nobody has a copy of `FORGE_REGISTRY_KEY`, because an older command created this
key without a file. `forge-ci bootstrap` keeps the stored key.
`forge-ci bootstrap --force` writes every secret again and needs a value for the
key, so never use it to change the key.

### Signature of the image

podman and cosign can check that this pipeline built an image. The pipeline
signs the digest of the image, and the registry holds the signature beside the
image. The digest is the checksum that names an image.

An Ed25519 key signs the image. The private key is in the secret that
`signature.imageSigningKeySecret` in `workspace/forge-ci.yaml` names. The
public key is in the file `image-keys.pem` of this repository. The registry of
engines has another key. forge-ci refuses one key for both, because a changed
build could otherwise hide the text of an image signature in `index.json`, and
the signature of the registry would then also count for the image. These
commands store the public key for images on your machine:

```sh
mkdir -p ~/.config/containers/registries.d
curl -fsSL -o ~/.config/containers/forge.pem https://raw.githubusercontent.com/alexandremahdhaoui/forge-self-factory/main/image-keys.pem
openssl pkey -pubin -in ~/.config/containers/forge.pem -outform DER | sha256sum
```

Compare the output with the line below, the fingerprint of the key for images:

```
7ba0bbfaec751a7d669644c1c4272c17e0da1517852aa266de45ad4b6c08ecf1
```

cosign checks one image. The flag `--insecure-ignore-tlog` tells cosign not to
ask a public log, because this image stands in no public log:

```sh
cosign verify --key ~/.config/containers/forge.pem --insecure-ignore-tlog ghcr.io/alexandremahdhaoui/forge:latest
```

cosign prints the repository beside `docker-reference` and does not compare
it with the repository of your command. podman refuses an image whose
signature names another repository.

podman checks every pull after you write two files. The file
`~/.config/containers/registries.d/forge.yaml` tells podman to look for
signatures:

```yaml
docker:
  ghcr.io/alexandremahdhaoui/forge:
    use-sigstore-attachments: true
```

The file `~/.config/containers/policy.json` names the key. Write the path of
your home directory in place of `/home/YOU`. Every other image stays allowed:

```json
{
  "default": [
    {
      "type": "insecureAcceptAnything"
    }
  ],
  "transports": {
    "docker": {
      "ghcr.io/alexandremahdhaoui/forge": [
        {
          "type": "sigstoreSigned",
          "keyPath": "/home/YOU/.config/containers/forge.pem",
          "signedIdentity": {
            "type": "matchRepository"
          }
        }
      ]
    }
  }
}
```

podman then refuses an image without a signature with the message
`A signature was required, but no signature exists`. The images from before
the first signed release have no signature.

Images keep an Ed25519 key until podman can read a signature with ML-DSA-65.
The registry of engines can change to an ML-DSA-65 key earlier, because it has
its own key. The change of the images starts when a released podman accepts an
image that a test key of the kind ML-DSA-65 signed. podman 5.7 and podman 6.2
cannot read this kind. forge-ci refuses such a key for images today, so
forge-ci needs a change on the same day.

### New key

A new key needs two releases, because an installed forge knows only the keys
of its own release.

1. Run this command with bash in any directory. The command writes the private
   key to `~/keys-to-save`, writes the public key to `~/registry-keys/new.pem`
   and stores the private key in a new secret. When GitHub refuses the secret,
   the command deletes both directories and you can run it again. The command
   refuses a name that GitHub shows in its list of secrets already.

   ```sh
   (
     umask 077
     secret=FORGE_REGISTRY_KEY_2
     names=$(gh secret list -R alexandremahdhaoui/forge-self-factory --json name --jq '.[].name') || exit 1
     ! printf '%s\n' "$names" | grep -qxF "$secret" || { echo "The secret $secret exists already, write a new name into the line secret="; exit 1; }
     for directory in ~/keys-to-save ~/registry-keys; do
       [ ! -e "$directory" ] || { echo "$directory exists, so another change of a key is not finished"; exit 1; }
     done
     mkdir ~/keys-to-save ~/registry-keys &&
     openssl genpkey -algorithm ML-DSA-65 -out ~/keys-to-save/"$secret".pem &&
     openssl pkey -in ~/keys-to-save/"$secret".pem -pubout -out ~/registry-keys/new.pem &&
     gh secret set "$secret" -R alexandremahdhaoui/forge-self-factory < ~/keys-to-save/"$secret".pem ||
     { rm -r ~/keys-to-save ~/registry-keys; echo "The key is not stored, run the command again"; exit 1; }
   )
   ```

   Use a name for the secret that no key had before. Only your user can read
   `~/keys-to-save`. Save the file of this directory in your password manager,
   and then delete the directory with `rm -r ~/keys-to-save`.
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
   Write the name of the new secret to `secrets` and `signature.registrySigningKeySecret` in
   `workspace/forge-ci.yaml`. The new key signs the next release. The key for
   images stays as it is.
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
| Step 2 with the new key at the top | The test of forge fails. Without the test, the job `build` stops with `wrong private key`, and nothing gets published. |
| Step 2 without the new key in the file | The test of forge fails. Without the test, the programs of this release refuse the next release. |
| Step 3 with the new key at the end, or a `go.mod` with the old commit | The test of forge fails for the wrong order. In both cases the job `build` stops with `wrong private key`, and nothing gets published. |
| A key with a missing letter or a missing line | The tests of forge fail. Every program that reads the file stops with `damaged key`. |
| A key with one exchanged letter | No test finds this mistake, because the text is a different valid key. The job `build` of step 3 stops with `wrong private key`. After you repair the key, the programs of step 2 refuse the next release. The command `cmp` in the steps finds it before the commit. |

A lost secret on GitHub is no lost key when the password manager holds the copy.
Write the copy to a file, and store it again with
`gh secret set NAME -R alexandremahdhaoui/forge-self-factory < FILE`.

A lost private key cannot sign the release of step 2. Run the commands of the
steps 1, 2 and 3 at once in this case, and commit only the file of step 3. An
installed forge then refuses the next release until you install the newest
forge.

A stolen private key can sign files that every installed forge accepts. Replace
the old key with one release in this case:

1. Run the commands of the steps 1 and 4 at once. `public-keys.pem` then holds
   only the new key. Keep the old secret until step 4 of this list.
2. Change the expected keys in the test
   `TestTheKeyFileOfThisReleaseHoldsExactlyTheseKeysInThisOrder` of forge to
   the row of step 4. Commit both files, and let every repository of the list
   use this commit.
3. Write the name of the new secret to `secrets` and
   `signature.registrySigningKeySecret`. The thief could read the key for
   images in the same step, so do the steps 1 to 3 of "New key for images" too.
   Then publish the release.
4. Delete the old secret on GitHub, and remove its name from `secrets`.
5. Install the newest forge on every machine. An older forge accepts files of
   the thief and refuses the new release.

### New key for images

A lost or stolen key for images needs a new key at once. The key of the
registry of engines stays as it is when only the key for images is lost.

1. Run this command with bash in any directory. The command writes the private
   key to `~/keys-to-save`, writes the public key to `~/image-keys/new.pem` and
   stores the private key in a new secret. When GitHub refuses the secret, the
   command deletes both directories and you can run it again. The command
   refuses a name that GitHub shows in its list of secrets already.

   ```sh
   (
     umask 077
     secret=FORGE_IMAGE_KEY_2
     names=$(gh secret list -R alexandremahdhaoui/forge-self-factory --json name --jq '.[].name') || exit 1
     ! printf '%s\n' "$names" | grep -qxF "$secret" || { echo "The secret $secret exists already, write a new name into the line secret="; exit 1; }
     for directory in ~/keys-to-save ~/image-keys; do
       [ ! -e "$directory" ] || { echo "$directory exists, so another change of a key is not finished"; exit 1; }
     done
     mkdir ~/keys-to-save ~/image-keys &&
     openssl genpkey -algorithm ed25519 -out ~/keys-to-save/"$secret".pem &&
     openssl pkey -in ~/keys-to-save/"$secret".pem -pubout -out ~/image-keys/new.pem &&
     gh secret set "$secret" -R alexandremahdhaoui/forge-self-factory < ~/keys-to-save/"$secret".pem ||
     { rm -r ~/keys-to-save ~/image-keys; echo "The key is not stored, run the command again"; exit 1; }
   )
   ```

   Use a name for the secret that no key had before, because GitHub replaces a
   secret with the same name without a question. Only your user can read
   `~/keys-to-save`. Save the file of this directory in your password manager,
   and then delete the directory with `rm -r ~/keys-to-save`.
2. Copy the public key into this repository and print its fingerprint. The
   command `cmp` prints nothing when the file is right:

   ```sh
   cp ~/image-keys/new.pem image-keys.pem
   cmp ~/image-keys/new.pem image-keys.pem
   openssl pkey -pubin -in image-keys.pem -outform DER | sha256sum
   ```

3. Write the name of the new secret to `secrets` and
   `signature.imageSigningKeySecret` in `workspace/forge-ci.yaml`. Write the new
   fingerprint into the section "Signature of the image". Commit both files and
   `image-keys.pem` together, and publish a release.
   When the secret and `image-keys.pem` hold no pair, the job `build` stops with
   `wrong private key`, and nothing gets published.
4. Tell each person who checks images to download `image-keys.pem` again and to
   compare the new fingerprint. podman and cosign then refuse the images of
   older releases, because the old key signed them.
5. Remove the name of the old secret from `secrets`, and delete the old secret
   on GitHub. Delete the directory `~/image-keys`, because step 1 of the next
   change creates it again.

A build of bad source code can name its own bad image, and the job `build`
signs this image. The review of the source code protects against that.

A signature for a bad image stays good until the key changes, also when the
job `release` refused the image. Do these steps when `build` signed an image
and somebody finds out that the image is bad:

1. Delete the artifact `signed-RUN-build` on the page of the run on GitHub.
   Delete the image from the registry when `release` published it.
2. Remove the bad source code.
3. Replace the key with the steps of "New key for images", because somebody
   could have downloaded the signature before. The same build could have named
   a bad program in the registry of engines, and the other key signed this
   registry. Replace that key too, with the steps for a stolen private key.

### Access to the private keys

The table shows who can read the private keys of the registry and of the images.

| Moment | Who can read the private keys |
|---|---|
| The command for the key ran, and `~/keys-to-save` still exists | The programs of your user on your machine. The shell history holds no key. |
| The copy is in the password manager | The owner of the password manager. |
| The secret is stored | Nobody. GitHub shows only the name of the secret. |
| The jobs `self-reconcile`, `evaluate`, `test` and `release` run | Nobody. These jobs do not use the secret, so GitHub does not send it. |
| The job `build` signs | `openssl` and the shell in the signing step, and the runner of GitHub. The other steps do not get the secret. |
| Any time | Everybody who can push a workflow to this repository. The token `FORGE_CI_GITHUB_TOKEN` can do that. Only the jobs `self-reconcile`, `evaluate` and `release` get this token. The jobs `test` and `build` run the code of other authors and do not get the token. |

The job `build` signs its files directly after the build. The signing step
runs the image `alpine/openssl`, pinned by its digest. The programs in this
image are identical to the packages of Alpine Linux. The step signs three
kinds of files. `SHA256SUMS` contains the digest of the archive with all built
files and of the result of the job. `index.json` contains the digest of every
engine program. The step writes one text for the image and one text for each
platform of the image, with a digest and the name of the repository, so the
build cannot choose the text of a signature. The step also signs one fixed test
text with each private key. The next step uses this signature to prove that the
private key belongs to its public key. The job `release` runs
`forge-ci verify` before it uses a file of the job `build`, so a file that
changed after the signature stops the release. The signature does not cover
the result of the job `test`.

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
