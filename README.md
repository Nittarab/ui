# shadcn/ui vitest pool benchmark harness

Benchmark-only harness for measuring the `@shadcn/react` and `@shadcn/helpers`
Ubuntu package test jobs from `shadcn-ui/ui` `.github/workflows/test.yml`, at the
pinned source `c666d3cf934de461faf5ebfb24717cf06ab3bbd5` (2026-12-08).

## Design

- **Orphan branch** `benchmark/vmthreads`: contains only this harness (this
  workflow + `benchmark/`). No inherited upstream workflows.
- **Exact push filter**: `on.push.branches: [benchmark/vmthreads]`. No
  `pull_request`, `pull_request_target`, `schedule`, or other triggers that
  could fire elsewhere in the fork.
- **Free GitHub-hosted runners only**: `runs-on: ubuntu-latest`, plus an
  explicit runner check step that fails unless `RUNNER_OS=Linux` and
  `RUNNER_ENVIRONMENT=github-hosted`.
- **Immutable source**: the job checks out the public upstream
  `shadcn-ui/ui` at the fixed SHA above (`persist-credentials: false`).
- **Read-only**: `permissions: contents: read`. No `id-token`, `packages`,
  secrets, deployments, or external reporting. No persisted checkout
  credentials. No cache (equal-fresh install every run).

## Arms (the single intentional change)

| arm        | vitest command                                          |
|------------|----------------------------------------------------------|
| baseline   | `pnpm exec vitest run ...` (default pool = `forks`)       |
| vmthreads  | `pnpm exec vitest run ... --pool=vmThreads`               |

Vitest 3.2.7 (the version pinned by `package.json`/`pnpm-lock.yaml` at this
SHA). Baseline uses the default pool (`forks`); the treatment adds exactly one
flag, `--pool=vmThreads`. No other flags/config differ between arms.

## Suites (reproduced from test.yml)

- `helpers` -> `packages/helpers`, 12 test files / 132 tests (node env).
- `react`   -> `packages/react` (jsdom config), 4 test files / 140 tests.
  (The package also has 3 `*.browser.test.*` files that run under a separate
  `test:browser` workflow, not the `react` package job — excluded here.)

## Measurements recorded per run

- `test_wall_s`: wall clock of the test command (date +%s.%N around it).
- `peak_tree_rss_kb/mb`: interval-sampled (100 ms) aggregate RSS of the test
  command's whole process tree (see `benchmark/mem-sample.sh`).
- `test_files/tests/passed/failed/skipped_pending`: from vitest JSON reporter.
- Runner image/CPU/RAM, node/pnpm/vitest versions, exact command.
- GitHub Actions job `created_at`/`started_at`/`completed_at` (collected via
  API after the run) -> queue time and full job time (excluding queue).

## How to run

Edit `benchmark/run.json` (`suite`, `arm`, `label`), commit and push to
`benchmark/vmthreads`. Each push triggers exactly one benchmark job.
