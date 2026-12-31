---
title: Create an environment from a file
description: Keep a client's Business Central setup in one small file in git, and create a sandbox with the same version, country and apps from it whenever you need one.
schema_type: HowTo
---

# Create an environment from a file

Write a client's setup down once: the BC version, the country and the apps. Keep that file in git next to your code. When you need the environment again, one command creates a new one and installs the apps.

This helps when:

- **you support several clients** and want each one's setup at hand, for a demo or to look into a problem;
- **a colleague or an AI assistant takes over** and should not have to ask which apps go in, and in which order;
- **you test on a clean environment** and delete it afterwards.

We call this file a **manifest**. It works from the [CLI](../cli/install.md), on every plan. The portal cannot read it yet.

## Write the file

Save this as `bcdock.manifest.yaml`:

```yaml
schema: bcdock-env/v1
name: contoso-demo
bcVersion: 28
country: au
region: australiaeast
apps:
  - file: ./apps/ContosoBase.app
  - file: ./apps/ContosoSales.app
```

It asks for a BC 28 environment with the Australian version, called `contoso-demo`, with two apps in it. Put your own `.app` files in an `apps` folder next to the manifest and change the names.

## Create the environment

```bash
bcdock env create --manifest bcdock.manifest.yaml
```

1. The CLI checks the file first. If something is wrong with it, or an `.app` file is missing, it tells you and creates nothing.
2. It creates the environment and waits until it runs, usually about 15 minutes.
3. It publishes the apps one by one, in the order of your list.

Then open it: `bcdock env get contoso-demo` shows its URL and user name, and `bcdock env credentials contoso-demo` shows the password.

Running the command again creates **another** environment, also called `contoso-demo`. Give the second one its own name, as shown [below](#change-a-field-for-one-run). While two environments have the same name, commands that get that name change nothing and list both, so you repeat them with a [short ID](../cli/exit-codes.md#when-two-environments-have-the-same-name) (bcdock 0.5.16 or later).

## The fields

| Field | Needed | What to write |
|---|---|---|
| `schema` | yes | Always `bcdock-env/v1` |
| `bcVersion` | yes | `28`, `28.5` or a full version: see [below](#which-version-to-write) |
| `country` | yes | The BC country version, such as `au` |
| `region` | no | `australiaeast` (Sydney), the only region today |
| `name` | no | The environment's name |
| `artifactType` | no | `Sandbox` (the default) or `OnPrem` |
| `multiTenant` | no | `true` (the default) or `false` |
| `apps` | no | The apps to install, in order. Leave it out for a standard environment |

`bcdock artifacts list --region australiaeast --fast-only` shows the versions and countries that are ready. If yours is not in the list, see [BC versions and regions](../reference/bc-versions.md).

### Which version to write

We keep recent versions ready and retire older ones, so a file that stays in git for months can name a version we no longer have.

- **`28`** takes the newest build of BC 28 that is ready. It keeps working the longest, so use it unless you have a reason not to.
- **`28.5`** stays on 28.5. It stops working when we no longer keep 28.5 ready.
- **A full version**, such as `28.5.54151.56140`, takes exactly that build. It stops working first.

When the version is gone, the command says so and creates nothing. Write a newer version in the file, or [request the old one](../reference/bc-versions.md), from BC 27 onward.

### Change a field for one run

To change a field for one run, pass the matching flag. This uses the same file with another name:

```bash
bcdock env create --manifest bcdock.manifest.yaml --name contoso-test
```

## Where the apps come from

Each app is either a file or part of a GitHub release.

**A file.** The path starts from the folder the manifest is in, not from the folder you run the command in:

```yaml
apps:
  - file: ./apps/ContosoBase.app
```

**A GitHub release.** Name the repository, the release tag and the file attached to that release:

```yaml
apps:
  - github: contoso/bc-base@v1.4.0
    asset: ContosoBase.app
```

- The attached file must be the `.app` itself. A ZIP with apps in it, which is what AL-Go for GitHub attaches, does not work. Unpack it and use `file`.
- For a private repository, set the environment variable `GITHUB_TOKEN` to a token that can read it.
- The tag is required. A tag can be moved to other files later, and then the same manifest installs a different app. If you must have exactly the same app every time, keep the `.app` file next to the manifest.
- The CLI looks for the release only after the environment is running. A wrong tag or file name shows up then, not at the first check.

## Put dependencies first

The CLI does not work out which app needs which. If `ContosoSales` depends on `ContosoBase`, list `ContosoBase` first. The same goes for the apps of an ISV: list everything they depend on. Microsoft's own apps are already there. [Third-party apps](third-party-apps.md) shows where to get an ISV's files.

## If an app fails

The CLI stops at the first app that fails, shows the error and ends with exit code `1`. The environment stays, with the apps before it installed. It keeps running and counts as running time, so either finish it or delete it.

To finish it, fix the app and publish it and the ones after it:

```bash
bcdock env publish contoso-demo ./apps/ContosoSales.app
```

Do not run `env create` again for this: that creates a second environment.

## What it cannot do

- Load data, such as a RapidStart package.
- Install an app straight from AppSource. Get the `.app` file from the ISV and list it as a file.
- Write a manifest from an environment you already have.
- Change an existing environment. It always creates a new one.

The CLI refuses a field it does not know, so a manifest never seems to work while part of it is ignored.
