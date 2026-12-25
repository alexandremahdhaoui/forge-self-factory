# FOLLOWUP — forge-self workspace

## Open

- 2026-12-25, order of the pushes for the first signed release. The old
  forge-ci publishes the new forge without a signature, so `main` of forge
  comes after `main` of forge-ci. A dry run with copies of the repositories
  and a fake GitHub proved this danger. The same dry run proved that no
  state between the steps below publishes anything. The last commit of every
  repository carries `[skip ci]`, except the last commit of this repository.
  0. Wait until no run of the pipeline works, because each job clones `main`
     again. Compare the newest release with `LastReleaseWithoutRegistry` in
     `pkg/engineregistry/reader.go` of forge. Both must be the same version.
  1. Create the pair of keys with the command in README.md, and commit
     the public key in forge. Push this commit to the branch
     `signed-registry` of forge. This push starts nothing, because only a
     push to `main` tells the pipeline.
  2. Set forge in the go.mod of forge-ci, forge-factory, forge-register,
     testenv-vm, forge-engine-container and forge-engine-kubernetes to this
     commit with `go get github.com/alexandremahdhaoui/forge@COMMIT` and
     `go mod tidy`. The programs of all six repositories carry the list of
     public keys of this commit. Run all stages after this step and not
     before, because this step changes the last commit of each repository.
  3. Push `main` of forge-ci, then forge-factory, then forge-register. A run
     that starts now stops while it installs the toolchain.
  4. Push `main` of forge-engine-container, forge-engine-kubernetes,
     testenv-vm and forge-dev-codegen in this order. The forge.yaml of
     forge-engine-kubernetes names an engine of forge-engine-container.
  5. Push `main` of forge. A run that starts now stops before its first write
     and says that the registry has no signature.
  6. Push `main` of this repository without `[skip ci]`. The first run writes
     the new workflow and pushes it. The second run tests, signs and
     releases all members. This push also deletes
     `.github/workflows/release.yaml`. forge-ci never deletes the file of a
     workflow that forge-ci.yaml no longer declares, so the commit holds
     the deletion.
  7. Set forge in the go.mod of both engine repositories to the released
     version, and delete the branch `signed-registry`.
  8. testenv-stack now belongs to forge, and step 4 deletes the old engine in
     forge-dev-codegen. Write `forge://testenv-stack` in every repository
     that uses the engine as soon as the release exists.
- 2026-09-08, closed: the interim pseudo-version pin is gone. This
  pipeline released v0.46.0 (revision f1e614159919) under `versioning.cap:
  v0`, golden-register carries it by proof on all five internal tracks,
  and every generated go.mod in the fleet renders from that track. What
  remains open from the same entry: this factory still declares no
  `languages`/`dependencies.go` block, so its four members' go.mod files
  are committed by hand (blocked on forge-self-register carrying go
  tracks, which needs the vulnerability feed).
- 2026-09-06, decided 2026-09-07: `versioning.cap: v0` is set. The
  policy scored `feat!:` as major and cut v1.0.0 and v1.0.1 before the cap
  was declared; both tags and releases are deleted and both registers'
  `/1.json` tracks retracted. Leftovers that no pipeline can clean and a
  human must: the ghcr image tags `v1.0.0` and `v1.0.1` (the token has no
  `packages` scope), the state repo's `releases/f2a538c2a0a1.json`,
  `releases/by-tag/v1.0.0.json` and the v1.0.1 pair (inert unless those
  exact revisions re-run), and the Go module proxy, which serves v1.0.x
  forever - the reason every go.mod had to move off it and none may go
  back.
- External dependencies still resolve from committed go.mod files. Move
  them to register entries once forge-self-register carries go tracks.
- The pipeline runs every stage that forge declares except `cluster`.
  The stage `cluster` tests testenv-kind, testenv-lcr and
  testenv-helm-install with a real kind cluster. The pipeline does not
  notice a mistake in these three engines. The jobs run inside the
  toolchain image. The image holds no docker, no kind, no helm and no
  kubectl. Two ways close the gap. Alexandre decides between them together
  with the image for bubblewrap.
  - A job directly on the GitHub runner. The runner `ubuntu-latest` holds
    Docker 28.0.4, Kind 0.33.0, Kubectl 1.37.3 and Helm 3.22.1. The image
    does not grow. forge-ci needs a new key, because one `container` holds
    for every job of the engine today. The job must also fetch `forge`
    before the first clone.
  - The four programs in the image. The image grows by 179 MB from
    2.42 GB. The docker client takes 43 MB, kind 11 MB, helm 66 MB and
    kubectl 59 MB. The GitHub runner already mounts the socket of its
    docker into the job. kind opens the cluster on 127.0.0.1 of the
    runner, and the job container does not reach that address. forge-ci
    needs a new key for container options such as `--network host`.
    Bubblewrap needs the same key for `seccomp=unconfined`.
  - Time. The stage took about four minutes on the development machine,
    and its 16 tests took between 39 and 67 seconds of that time. The image of the
    cluster node adds a download of 388 MB for each run on GitHub. A run
    on GitHub is not measured.
- The stage `integration` of forge starts the programs in `build/bin`.
  The stage `generated` builds these programs, so the target
  `forge-generated` stands before `forge-integration`. The integration
  tests of go-gen-bpf need clang and llvm-strip, so the toolchain script
  installs clang and llvm.
  The integration tests of go-gen-protobuf are skipped, because the job
  holds no protoc.
- mockery and golangci-lint are literal pins in `toolchain.binaries`;
  they become register tracks the day forge-self-register carries go
  tracks, which is the first open item.

- The image pin still resolves from this pipeline's own register, so each
  real release costs one `forge-ci: self reconcile` push and one run that
  skips at evaluate. Adopting the image by proof instead (as golden does,
  from a register its release never writes) would remove that run; it
  belongs with the cross-register propagation study.

## Decided
- 2026-09-08: this factory releases forge-dev-codegen. Nothing did.
  Every golden language repo names its engines by module path - the
  logging, telemetry and resilience generators, the four cli cells, the
  three rest cells - and with no tag they resolved only from a sibling
  checkout, so no consumer outside golden's own workspace could use
  them. It is toolchain, so the toolchain factory versions it: a member
  and a pipeline repo here, and a golden pipeline repo too, because
  golden's canary runs its cobra demo and a target may only name a
  pipeline repo. golden keeps it in ignoreRepos, so one factory tags it.
  Its own unit stage cannot run anywhere: those cases drive cargo
  against a sibling checkout named songe-common, which is a member of no
  factory. Its lint runs here; the unit gate waits on that checkout
  being declared somewhere.
- 2026-09-08: profile: was folded into kind:. An engine declared
  `kind: mcp-server` plus `profile: builder`, two keys for one question,
  and the profile decided the tools while the kind decided the program.
  kind now names the contract - builder, test-runner, testenv-subengine,
  dependency-detector - and mcp-server keeps its own layout.tools. A
  contract kind that also declares tools is refused. profile: is still
  read so a checkout written before the fold generates, and it is
  refused once every repo has moved.
- 2026-09-08: an engine answers its own kind over config-validate.
  Nothing reads it yet; the callers that today repeat a type key beside
  every use of an engine are what it is for.
- 2026-09-08: the generated gate starts without an artifact store.
  Found by the fold: the freshness rule records the inputs a generator
  read and the output it wrote, and not the generator between them, so
  a changed template left every engine's committed code stale while
  every digest still matched. The build skipped, and the gate that
  exists to catch exactly this passed. Clearing the store makes the
  comparison against what the generator emits today. The deeper fix -
  the generated output depending on its generator - is not done: it
  needs the tool's identity in the record, and for an engine run from
  source there is no binary to hash. A decision to bring back.

- 2026-09-06: the pipeline declares a semantic versioning policy that
  ignores `ci:` and `forge-ci:` commits, and `release-artifacts` ignores
  forge-self-register. Before that, a release moved the register's image
  pin, the moved pin re-rendered the workflow, the re-render pushed, the
  push ran, and the run released again: v0.45.68 to v0.45.108 are
  forty-one identical builds minted every 33 minutes from 2026-09-05
  19:31 with no member change. They stay: consumers pin by register, and
  the register's current v0.45.108 works. forge-ci separately gates the
  phased run on a superseded self-reconcile, which the whole apply already
  did and the rendered jobs did not.

- 2026-08-23: the toolchain lives under its own factory. Every forge and
  forge-* runnable declares forge-self-factory. No exceptions to the model.
- 2026-08-23: members keep committed go.mod and go.sum. No member
  declares a language, so sync never rewrites them. Superseded in part on
  2026-09-04: the committed manifests no longer exist to let
  `go run <module>@<version>` seed CI - see below.
- 2026-09-04: the pipeline's jobs run in the published toolchain image,
  register-resolved from `internal:ghcr.io/alexandremahdhaoui/forge`,
  seeded at v0.45.62. `bootstrapCommand` is `forge clone`, the same line
  golden uses, and `toolchainScript` stays: the image supplies `forge`
  for the first clone only, and every real step runs the four binaries
  built from the checked-out members. Run 66 died on the proxy seed:
  `go run <module>@<version>` looks up `@latest` to report deprecation
  and found the tag `release-artifacts` had cut eleven seconds earlier,
  which sum.golang.org had not indexed. This reverses the earlier
  decision that forge-self must never run in its own image; the brick
  risk stands, and the recovery is a one-line pin edit in the register.
- 2026-09-04: substages carry `needs:`; the stage list is
  test -> build -> release, with the three publishes ordered inside the
  release stage. `jobs: stage`, so a run is five jobs. `publish-members`
  also publishes the image track, so the pin advances by proof rather
  than by hand.
- 2026-08-23: publish is the only door into the internal track. The
  pipeline publishes each member with the minted revision as provenance.
