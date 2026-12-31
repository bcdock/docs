---
title: AL-Go for GitHub - build and test on BCDock, no Docker
description: Run an AL-Go for GitHub build on a GitHub-hosted Linux runner. One file, one secret and a few settings; each build compiles against a fresh BCDock environment, runs your tests there and deletes it. Setup, what to expect, and the limits.
schema_type: HowTo
---

# AL-Go for GitHub

Goal: your [AL-Go for GitHub](https://github.com/microsoft/AL-Go) per-tenant extension (PTE) or AppSource app repo builds on a GitHub-hosted `ubuntu-latest` runner, with no Docker. Each build creates a fresh BCDock environment, compiles your apps with that environment's own compiler and symbols, publishes them, runs your test codeunits in it with AL-Go's own test runner, and deletes it. Test results appear in AL-Go's own test summary, and a failing test turns the build red.

You add one file, one secret and a few settings to your repo. You don't edit AL-Go's workflow files, so AL-Go's own updates leave your setup alone.

## What to expect

- **About 8 to 9 minutes per run when a pool is ready**, measured on a small sample app with Business Central 29.1: creating the environment took 3 minutes, and compiling, publishing and testing took about 2.5 minutes together. When no pool is ready, creating the environment took 11 to 13 minutes, and the run about 17. Larger apps take longer to compile, publish and test.
- **No full Business Central artifact is downloaded to the runner.** Symbols and the compiler come from the environment. Two files Microsoft's test client needs (about 5 MB) are read from Microsoft's public artifact.
- **Each build is billed like any BCDock environment**: the active time of its environment, per second, from create to delete. See [pricing](https://bcdock.io/pricing).
- **The environment is deleted when the build finishes**, green or red, including after a compile error or an environment that does not start.
- **Code cops run as in any AL-Go build.** `enableCodeCop`, `enableAppSourceCop`, `enablePerTenantExtensionCop` and `enableUICop` use the analyzers that ship with the environment's own compiler, so they match its Business Central version. `customCodeCops`, `rulesetFile`, `enableExternalRulesets` and `failOn` work too: AL-Go does the compiling itself.
- **Your latest release is used as in any AL-Go build.** AL-Go installs it in the environment first and your new build over it, and AppSourceCop checks for breaking changes against it.
- **`disabledTests.json` works** as in any AL-Go build.
- **Lines that start with `BCDock:`** in the build log are the steps BCDock runs.

## Prerequisites

- An AL-Go for GitHub PTE or AppSource app repo, for example one created from Microsoft's [AL-Go-PTE](https://github.com/microsoft/AL-Go-PTE) or [AL-Go-AppSource](https://github.com/microsoft/AL-Go-AppSource) template, with your app and test app folders.
- The [BCDock CLI](../cli/install.md) on your own computer, signed in with `bcdock auth login` to the company your builds will use. This page uses it to look up your region and the versions you can build on. The build installs its own copy.
- A BCDock API key with `env:read` and `env:write` scopes, from [app.bcdock.io/profile/api-keys](https://app.bcdock.io/profile/api-keys).
- Your BCDock company's default region set to where you want build environments (`bcdock companies set-location <country-code> --region <azure-region>`). Each build environment is created there. `bcdock me show` shows the current one in its `REGION` column.

## Setup

### 1. Add the API key as a repo secret

In GitHub: **Settings > Secrets and variables > Actions > New repository secret**. Name it `BCDOCK_TOKEN` and paste the key.

### 2. Add the BCDock file

Download [PipelineInitialize.ps1](https://docs.bcdock.io/al-go/PipelineInitialize.ps1) into your repo's `.AL-Go` folder. From the root of your repo, in PowerShell:

```powershell
Invoke-WebRequest https://docs.bcdock.io/al-go/PipelineInitialize.ps1 -OutFile .AL-Go/PipelineInitialize.ps1
```

AL-Go runs this file at the start of each build. It installs the BCDock CLI on the runner and loads the build steps that ship inside it, so you get fixes without changing your repo. To read those steps, run `bcdock al-go export --out <folder>`. In a repo with more than one AL-Go project, add the file to the `.AL-Go` folder of each project that should build on BCDock.

### 3. Settings

In `.github/AL-Go-Settings.json`, add:

```json
  "githubRunner": "ubuntu-latest",
  "githubRunnerShell": "pwsh",
  "trustedNuGetFeeds": [
    { "url": "https://api.bcdock.io/nuget/v3/index.json", "authTokenSecret": "BCDOCK_TOKEN" }
  ]
```

The first two run the build job on Linux. AL-Go's other, short jobs stay on GitHub's Windows runners unless you change them. The `trustedNuGetFeeds` entry is what makes AL-Go hand your `BCDOCK_TOKEN` secret to the build; no packages come from it.

In `.AL-Go/settings.json`, set `country`, point `artifact` at Business Central 28 or later for the same country, and turn the compiler folder on:

```json
  "country": "au",
  "artifact": "bcartifacts/sandbox/29.1/au/latest",
  "useCompilerFolder": true
```

Use your own major.minor and country, from `bcdock artifacts list --region <your-region> --fast-only`, which lists what BCDock can create now. Give the version as major.minor (`29.1`), not a full build: BCDock then creates the newest build of 29.1 that it has ready, so the pipeline keeps working when a new build lands, while a pinned full build stops working once it is retired. Set `country` to the artifact's country: when the two differ, AL-Go swaps the artifact's version for the newest build of that release, which BCDock may not have yet.

If your app depends on a third-party app, also name the vendor's NuGet feed. For example, for Continia's apps:

```json
  "trustedNuGetFeeds": [
    { "url": "https://api.bcdock.io/nuget/v3/index.json", "authTokenSecret": "BCDOCK_TOKEN" },
    { "url": "https://pkgs.dev.azure.com/continia-repository/ContiniaBCPublicFeeds/_packaging/AppSourceApps/nuget/v3/index.json" }
  ]
```

Each build then installs that app, and every app it depends on, into its environment before compiling yours: the version for your Business Central release, in dependency order. This adds to every build: Continia Expense Management and the 11 apps it depends on took about 8 minutes to install in our test build. The vendor's own setup or activation is not needed to build and test against its objects.

### 4. Run a build

Commit and push, then run **CI/CD** from the **Actions** tab (or push to `main`). The run's summary shows AL-Go's test table.

A repo you have just created from Microsoft's template also shows the warning `There are updates for your AL-Go system`. It comes from AL-Go, not from this setup, and does not affect the build. Running AL-Go's **Update AL-Go System Files** workflow leaves the BCDock file alone.

## Limits

- **Business Central 28 or later**, sandbox artifacts, with AL-Go's PTE and AppSource templates. Tested with AL-Go for GitHub v10.1. The BCDock file sets values inside AL-Go's pipeline that AL-Go offers no setting for, so a later AL-Go version may need a BCDock update; the build stops with a message that says so.
- **Third-party dependencies come from NuGet feeds that need no sign-in.** Dependencies published by Microsoft are already in the environment. A feed that needs a token, GitHub Packages and `appDependencyProbingPaths` are not supported yet: when no usable feed has a dependency, the build stops and names it before installing anything. The `patterns` and `fingerprints` properties of a feed entry are not applied yet, so every feed that needs no sign-in is searched for every dependency. To install a third-party app by hand instead, see [Install a third-party app and build a PTE on it](third-party-apps.md).
- **AppSource apps you depend on install when their publisher shares runtime packages.** Any publisher that puts its apps' runtime packages on a NuGet feed that needs no sign-in works: add that feed as in [step 3](#3-settings). When a publisher shares only symbols, such as the symbols packages on Microsoft's AppSource symbols feed, there is nothing to install. For such an app the build stops and names it; ask its publisher for a runtime package feed.
- **Apps that use DotNet types do not compile.** This affects only apps with `"target": "OnPrem"` that declare `dotnet` types. The older scripts have the same limit.
- **`additionalCountries` is not supported.** The build stops and says so. Build each country as its own AL-Go project instead.
- **Signing and delivery to AppSource were not tested.** AL-Go runs them on the runner after the build, without the environment.

## Cancelled runs

A run that is cancelled mid-build deletes its environment, normally within a minute. This covers the **Cancel** button in GitHub, and a second push to a pull request while its build is running: AL-Go cancels the older build by default. The build log then says `BCDock: build cancelled, deleting environment`.

This needs the runner to be alive. If the runner itself stops, for example because it loses its connection or a self-hosted machine is switched off, nothing deletes the environment and it keeps billing. After such a run, check what is left:

```bash
bcdock env list
bcdock env delete algo-<run-id>-<suffix>
```

Build environments have names that start with `algo-` and the id of the GitHub run (the last part of the run's address). Check that no build is still using one before you delete it: a running build's environment is in the same list.

## Moving from the older scripts

Setups with the twelve older override scripts in `.AL-Go` keep working. To move to the one-file setup:

1. Delete the older BCDock files from `.AL-Go`: `_bcdock.ps1`, the `bcdock` folder, `CompileAppInBcContainer.ps1`, `DockerPull.ps1`, `GetBcContainerAppInfo.ps1`, `ImportTestToolkitToBcContainer.ps1`, `InstallMissingDependencies.ps1`, `NewBcContainer.ps1`, `PublishBcContainerApp.ps1`, `RemoveBcContainer.ps1` and `RunTestsInBcContainer.ps1`. Any that stay keep replacing AL-Go's own steps.
2. Do [step 2](#2-add-the-bcdock-file), which replaces `PipelineInitialize.ps1`, and add the `trustedNuGetFeeds` entry from [step 3](#3-settings).
3. If you had added `BCDOCK_TOKEN,` to the `secrets:` line in the workflow files, you can take it out.

What changes for you: AL-Go now compiles your apps and runs your tests itself, instead of BCDock scripts doing it. The test step takes longer, about 70 seconds instead of about 15 on our sample app, because AL-Go's test runner opens a web client session in the new environment. `additionalCountries` now stops the build (see [Limits](#limits)).

## When something fails

| You see | What it means |
|---|---|
| `BCDOCK_TOKEN did not reach the build` | The repo secret or the BCDock entry under `trustedNuGetFeeds` is missing. |
| `BC <version> is not supported` | The `artifact` setting is earlier than Business Central 28. |
| `No ready image matches BC <major.minor>` | BCDock has no ready build of that release in your region. The error lists the ones it has; use one of those in `artifact`. |
| `No BC artifact for <version>` | BCDock cannot create that version yet. Pick one from `bcdock artifacts list --region <your-region> --fast-only`, and check that `country` matches the artifact's country (see [step 3](#3-settings)). |
| `could not read your account with BCDOCK_TOKEN` | The key in the `BCDOCK_TOKEN` secret is wrong or revoked. Mint a new one and update the secret. |
| `no region for the build environment` | Your company has no default region (`bcdock me show` shows an empty `REGION`). Set one with `bcdock companies set-location`. |
| `these dependencies cannot be installed from the NuGet feeds in your AL-Go settings` | One of your apps depends on a third-party app that none of your feeds has for your Business Central release. Add the vendor's feed to `trustedNuGetFeeds` ([step 3](#3-settings)), or check that the vendor publishes a version for your release. |
| `this AL-Go version changed how its pipeline works` | Check this page for the supported AL-Go version. |
| `could not delete environment <name>` | The build could not remove its environment, which keeps billing. Delete it: `bcdock env delete <name>`. |
| `There are test failures!` | Your tests ran and some failed; the log and the test table show each one. |

## Next steps

- [GitHub Actions](github-actions.md) - a fresh environment per pull request, outside AL-Go
- [AL extension loop](al-extension-loop.md) - the same compile and publish steps from your terminal
- [Limitations](../reference/limitations.md) - what BCDock environments support today
