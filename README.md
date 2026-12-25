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
The first command creates the pair of keys. The second command adds the
public key to forge.

```sh
openssl genpkey -algorithm ed25519 | tee >(openssl pkey -pubout > ~/forge-registry-public-key.pem) | gh secret set FORGE_REGISTRY_KEY -R alexandremahdhaoui/forge-self-factory
cat ~/forge-registry-public-key.pem >> pkg/engineregistry/public-keys.pem
```

Run the second command in the repository forge and commit the file. forge-ci
must name this commit of forge in its `go.mod` before the next release. When
you change the key, put the new public key above the old one in the file. The
old key stays, because an older release keeps its signature.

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
