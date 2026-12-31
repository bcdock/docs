---
title: GitHub Actions - ephemeral BC environments per pull request
description: Spin up a fresh BC environment on PR open, compile and publish your extension into it, run your AL tests, and tear down on close. Complete workflow template.
schema_type: HowTo
---

# GitHub Actions

Goal: every PR gets a fresh BC environment, the extension built from the PR branch is compiled against it and published into it, your AL tests run in it, and it tears down when the PR closes. Provisioning the env is the long step (about 15 minutes); compile, publish and tests run in the minutes after. If you use AL-Go for GitHub, follow [AL-Go for GitHub](al-go.md) instead: it does all of this inside AL-Go's own build.

## Prerequisites

- A `BCDOCK_TOKEN` in your repo's GitHub secrets (`Settings → Secrets and variables → Actions → New repository secret`). Mint from `app.bcdock.io/profile/api-keys` with `env:read` + `env:write` scopes.
- A `bcdock.yaml` at the repo root (optional but recommended) so flag defaults don't have to repeat across jobs.
- Nothing to install by hand: the [`bcdock/setup-bcdock`](https://github.com/bcdock/setup-bcdock) action installs the CLI and authenticates it in one step. To do it yourself instead, see [Without the action](#without-the-action).

## Workflow template

The template expects your extension in `app/` and its test app in `test/`, each with its own `app.json`. If your folders have other names, change the paths. If you have no test app yet, leave out the four test steps.

Save as `.github/workflows/bcdock-pr.yml`:

```yaml
name: BC test environment

on:
  pull_request:
    types: [opened, synchronize, closed]
    branches: [main]

# Each PR gets its own env; new pushes to the same PR reuse it.
concurrency:
  group: bcdock-pr-${{ github.event.pull_request.number }}
  cancel-in-progress: false

# The PR comment step posts with the job's GITHUB_TOKEN.
permissions:
  contents: read
  pull-requests: write

# Every run: step below is PowerShell 7 (pwsh is installed on GitHub's Linux, Windows and macOS runners).
defaults:
  run:
    shell: pwsh

env:
  ENV_NAME: pr-${{ github.event.pull_request.number }}
  # A major.minor: BCDock creates the newest build of 28.5 with a ready image in your region.
  # A full version pins one build, but retired builds stop working; major.minor keeps up.
  # For BC 29, add an actions/setup-dotnet step with dotnet-version 10.0.x before the
  # compile step: from BC 29 the AL compiler runs on .NET 10.
  BC_VERSION: "28.5"

jobs:
  provision-and-publish:
    if: github.event.action != 'closed'
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      # Installs the CLI and authenticates it for the rest of the job.
      - uses: bcdock/setup-bcdock@v1
        with:
          token: ${{ secrets.BCDOCK_TOKEN }}

      - name: Create or resume environment
        run: |
          bcdock env get $env:ENV_NAME -o json *> $null
          if ($LASTEXITCODE -eq 0) {
            # The PR already has an environment: make sure it is running.
            # A resume that fails does not fail the step (for example, when the environment
            # is already running).
            bcdock env resume $env:ENV_NAME --wait --wait-timeout 30m
            exit 0
          }
          # Create one only when there is none (exit 5). Any other failure stops the job,
          # for example when two environments have this name: one more would only add cost.
          if ($LASTEXITCODE -ne 5) {
            bcdock env get $env:ENV_NAME
            exit 1
          }
          bcdock env create --name $env:ENV_NAME --version $env:BC_VERSION --country au `
            --region australiaeast --wait --wait-timeout 30m

      - name: Pull AL symbols
        run: bcdock env download-symbols $env:ENV_NAME --app-json app/app.json --out-dir app/.alpackages

      - name: Compile extension
        run: bcdock al compile --env $env:ENV_NAME --project app --package-cache app/.alpackages --out build/MyExtension.app

      - name: Publish into BC
        run: bcdock env publish $env:ENV_NAME build/MyExtension.app

      - name: Comment env URL on PR
        env:
          GH_TOKEN: ${{ github.token }}
        run: |
          $bc = bcdock env get $env:ENV_NAME -o json | ConvertFrom-Json
          $body = "BC environment ready: $($bc.webClientUrl)`n`nSign-in credentials: run ``bcdock env credentials $($bc.name)``"
          gh pr comment ${{ github.event.pull_request.number }} --repo $env:GITHUB_REPOSITORY --body $body

      # The extension is in the environment now, so its symbols download with the rest.
      - name: Compile test app
        run: |
          bcdock env download-symbols $env:ENV_NAME --app-json test/app.json --out-dir test/.alpackages
          if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
          bcdock al compile --env $env:ENV_NAME --project test --package-cache test/.alpackages --out build/MyTests.app

      - name: Publish test app
        run: bcdock env publish $env:ENV_NAME build/MyTests.app

      # A failed test fails the job. The environment is still hibernated below.
      - name: Run AL tests
        run: bcdock al test build/MyTests.app --env $env:ENV_NAME --junit test-results.xml

      - name: Keep the test results
        if: always()
        uses: actions/upload-artifact@v4
        with:
          name: test-results
          path: test-results.xml

      - name: Hibernate when done (drops billing to the stored rate)
        if: always()
        run: |
          bcdock env hibernate $env:ENV_NAME --wait
          # A failed hibernate is a billing concern, not a build result: never fail the job on it.
          exit 0

  teardown:
    if: github.event.action == 'closed'
    runs-on: ubuntu-latest
    steps:
      - uses: bcdock/setup-bcdock@v1
        with:
          token: ${{ secrets.BCDOCK_TOKEN }}

      - name: Delete environment
        # Exit 5 means there was no environment to delete: the PR closed before one was
        # created, or it was deleted already. Any other failure fails the job, so an
        # environment is never left running unnoticed. Needs bcdock 0.4.2 or later.
        run: |
          bcdock env delete $env:ENV_NAME --force --wait
          if ($LASTEXITCODE -eq 5) { exit 0 }
          exit $LASTEXITCODE
```

## Running your AL tests

The template publishes your test app next to your extension and runs every test codeunit in it with [`bcdock al test`](../cli/reference/bcdock_al_test.md). A failed test fails the job, so the PR shows a red check. The log lists each codeunit with its passed and failed tests, and the full results are attached to the run as `test-results`, in JUnit format.

What it needs:

- **Business Central 28 or later.** Older versions cannot run tests from outside, and the command says so before it does anything.
- **The .NET 8 runtime or later, with ASP.NET Core**, on the runner. GitHub's own runners have it. On a self-hosted runner, check with `dotnet --list-runtimes`.
- **Your extension under `dependencies` in the test app's `app.json`**, as for any AL test app. Microsoft's cloud test libraries, such as Library Assert, are already in the environment. `Tests-TestLibraries` is not: from BC 28 its cloud parts are in `Application Test Library`, so depend on that instead.

When the test step is red, the log says which of two things happened:

| What happened | Exit code of `bcdock al test` | What to do |
|---|---|---|
| The tests ran and at least one failed. The log names each failed test with its error and call stack. | 6 | Fix the code or the test. |
| The tests could not run: the environment is older than BC 28, .NET is missing on the runner, or the test tool or the environment failed. | 7 | Read the error in the log. |

GitHub shows `exit code 1` for both, because that is how a PowerShell step ends after any failure. If your own script needs to tell them apart, read `$LASTEXITCODE` inside the step, as the `teardown` job does.

To run only some codeunits, add `--codeunit 50100`, once for each.

**If you use AL-Go for GitHub**, you do not need this workflow. Follow [AL-Go for GitHub](al-go.md): AL-Go runs your tests in a BCDock environment and shows them in its own test summary.

## One environment for one run

When a job needs a fresh environment and nothing more, let the action create it. It waits until the environment is running and gives you its id and URL as outputs:

```yaml
- uses: bcdock/setup-bcdock@v1
  id: bcdock
  with:
    token: ${{ secrets.BCDOCK_TOKEN }}
    create: true
    name: run-${{ github.run_id }}
    bc-version: "28.5"  # the newest ready build of BC 28.5
    country: au

- shell: pwsh
  run: "BC is at ${{ steps.bcdock.outputs.env-url }}"

# ... publish, test ...

- name: Delete environment
  if: always()
  shell: pwsh
  run: bcdock env delete "run-${{ github.run_id }}" --force --wait
```

The action never deletes what it creates, so the delete step is yours. Delete by the name you chose: that also cleans up after a create that failed part way.

## Without the action

The action is a convenience over two steps you can write yourself: install the CLI, and set `BCDOCK_TOKEN` for every step that calls it.

```yaml
env:
  BCDOCK_TOKEN: ${{ secrets.BCDOCK_TOKEN }}

steps:
  - name: Install bcdock
    shell: pwsh
    run: Invoke-RestMethod https://cli.bcdock.io/install.sh | sh
```

The install script covers Linux and macOS runners. On a Windows runner, use the action, or the Windows script. It installs to your user folder, so add that folder to `GITHUB_PATH` for the steps after it:

```yaml
  - name: Install bcdock (Windows runner)
    shell: pwsh
    run: |
      Invoke-RestMethod https://cli.bcdock.io/install.ps1 | Invoke-Expression
      Add-Content $env:GITHUB_PATH "$env:LOCALAPPDATA\Programs\bcdock"
```

## Patterns worth knowing

### Hibernate, don't delete, between pushes

A PR with 10 pushes to the same branch = 10 workflow runs. If each run creates a fresh env, you pay ~10 active provisions + 10 deletions. Hibernating between runs and resuming on the next push:

- Same active runtime per run (the env is running while your pipeline uses it)
- Between runs, the env sits at the much-lower stored rate
- Resuming a hibernated env usually takes about 4 minutes, against about 15 for a create. If no server with room is running in your region, one has to start first, and the resume takes about 10 to 15 minutes. Size your wait for that case: the template's `--wait-timeout 30m` covers it, and a job `timeout-minutes` should leave at least 20 minutes for the resume step.

The template above does this: it resumes when `bcdock env get` finds the environment, creates it when there is none (exit `5`), and stops on any other error.

### Concurrency group per PR

```yaml
concurrency:
  group: bcdock-pr-${{ github.event.pull_request.number }}
  cancel-in-progress: false
```

Without this, a fast `git push` followed by `git push --force` can run two jobs in parallel that both try to publish the same extension into the same env. The second one wins but the first wastes pool time and may corrupt the package state mid-install.

### Don't fail the whole job on hibernate failure

```yaml
- name: Hibernate when done
  if: always()
  shell: pwsh
  run: |
    bcdock env hibernate $env:ENV_NAME --wait
    exit 0
```

The `exit 0` after the command ends the step green whatever `bcdock` returned. A failed hibernate (env already in `error` state, etc.) shouldn't mark the job red - that's a billing concern, not a build result. The `if: always()` guarantees the step runs even when an earlier step failed.

### Per-PR teardown on close

The `teardown` job triggers on `closed` (whether merged or abandoned). If a PR sits closed without teardown, you keep paying the stored rate until manually cleaned up - the autoscaler doesn't garbage-collect customer envs.

For very long-lived PRs (multi-week WIP branches), you might want **scheduled hibernate**:

```yaml
on:
  schedule:
    - cron: '0 18 * * *'  # 6pm UTC daily
```

## Secret hygiene

- **Never** print `BCDOCK_TOKEN` to logs. GitHub auto-masks anything matching `secrets.*`, but a debug trace or an accidental print of a variable built from it defeats that.
- **Scope the token narrowly** - `env:write` is enough for the standard loop; don't add scopes the workflow doesn't actually use.
- **Rotate** when contributors leave. The portal's API keys page lets you revoke a single key without touching others.
- **One token per repo**, not one per CI vendor. Reduces blast radius and makes audit log entries easy to attribute.

## Cost shape

For a busy team running per-PR environments, the typical workload looks like:

- **Active runtime is short.** ~5 min per push, ~3 pushes per PR, so even at 10 PRs/day the cumulative active time per env is on the order of hours, not days.
- **Stored time dominates the env's life.** Open PRs sit hibernated between pushes; closed PRs trigger the teardown job. The stored rate is much lower than the active rate per hour.

The cost-shape lever is hibernate-between-pushes plus teardown-on-close. The headline alternative is one always-on shared "BC test server" billed at the active rate 24/7, with serialised tests and the inevitable shared-state corruption.

Current rates live on the [pricing page](https://bcdock.io/pricing).

## Next steps

- [`bcdock/setup-bcdock`](https://github.com/bcdock/setup-bcdock) - the action's inputs and outputs
- [Authentication](../cli/auth.md) - scope details for the token
- [AL extension loop](al-extension-loop.md) - what each step in the workflow actually does
- [Exit codes](../cli/exit-codes.md) - what your CI should do on each failure mode
