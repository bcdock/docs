---
title: BC versions and regions
description: Which Business Central versions BCDock supports, in which Azure regions, with which country localisations and artifact types. The live source is the artifact catalog API.
---

# BC versions and regions

BCDock provisions environments along three independent dimensions: **BC version × country localisation × artifact type**. Not every combination exists - Microsoft publishes BC artifacts for specific country/version pairs, and we mirror what's available.

The **live source of truth** is the artifact catalog. From the CLI:

```bash
bcdock artifacts list --region australiaeast
```

That returns every version × country combination available in that region, with a `hasVmImage` flag indicating which combinations have a pre-built BCDock image (fast provisioning) vs which cannot be created yet (request those from the portal).

This page is a structural reference: what shape the matrix takes, what each dimension means, and where we provision today.

## Dimensions

### Major and minor versions

BC follows a `<major>.<minor>` numbering - major releases are roughly biannual, minor releases monthly. We support recent majors (typically the current one and the previous one, sometimes the one before that during transition windows). Within a supported major, all minor releases are available unless explicitly retired.

The `Active` set - the BC versions our autoscaler will keep pools running for - is curated. Versions outside the Active set go into `Draining` mode (existing envs continue, no new allocations) and are eventually retired entirely.

### Country localisation

BC's country localisation determines the chart-of-accounts shape, tax behaviour, regulatory features, and a few thousand fields' worth of country-specific defaults. We currently provision the localisations Microsoft publishes - typically `au`, `us`, `gb`, `de`, plus the W1 ("worldwide") base.

Every environment is locked to its country at create time. Cross-country migration of a running env is not supported (BC's data shape differs).

### Artifact type

Two values: `Sandbox` and `OnPrem`. `Sandbox` is the common case and matches the online environments you are most likely developing against. `OnPrem` is for when you specifically need the on-premises feature surface to test on-premises behaviour.

Microsoft states these images are for test and development and are not supported in production, and we do not allow production use either - see [reference/limitations § Sandbox and testing use only](limitations.md#sandbox-and-testing-use-only).

## Regions where we provision

We provision in Sydney (`australiaeast`) today. [Tell us](mailto:support@bcdock.io) if you need another region.

An environment and its hibernation backups stay in the region you create it in. For its passwords, see [data residency](limitations.md#compliance-scope). `bcdock config regions` shows the regions you can use now.

## Querying the live matrix

### From the CLI

```shell
# Versions in a region
bcdock artifacts list --region australiaeast

# Filter by country
bcdock artifacts list --region australiaeast --country au

# Only versions that provision fast (have a VM image)
bcdock artifacts list --region australiaeast --fast-only

# Include preview / insider builds
bcdock artifacts list --region australiaeast --include-preview

# Create one: --accept-insider-eula accepts the Business Central Insider EULA for it
bcdock env create --version VERSION --country au --region australiaeast --accept-insider-eula

# Country codes available
bcdock artifacts countries

# Regions available
bcdock config regions
```

### What the response looks like

```json
{
  "region": "australiaeast",
  "versions": [
    {
      "versionFull": "27.5.40123.50000",
      "versionMajor": 27,
      "versionMinor": 5,
      "country": "au",
      "countryName": "Australia",
      "artifactType": "Sandbox",
      "isPreview": false,
      "category": "Current",
      "hasVmImage": true
    },
    ...
  ]
}
```

The `category` field distinguishes `Current` (recommended), `LTS` (long-term support), and `Insider`/`Preview` channels.

`hasVmImage: true` means a new environment takes about 15 minutes (sooner when a pool with room is already running). `hasVmImage: false` means it cannot be created yet: request the version from the portal or with `bcdock artifacts request <version> --country <c>`, and we build it. Requests are open from BC 27 onward. For an older version, email support@bcdock.io.

## Choosing a version and country

Two practical rules:

1. **Pick a `hasVmImage: true` combo if you can.** It's not just faster on first provision - every subsequent provision in that combo amortises against the same image. Building an image for a combo only one customer ever uses is wasted infrastructure.
2. **Match country to your customer.** AL extension behaviour differs by localisation (especially around chart of accounts, tax setup, and the standard reports). If you're testing for an Australian client, use `au`; for a German client, use `de`.

## Lifecycle

BC versions move through three platform-level states (separate from the env lifecycle states):

- **Active** - pools are kept warm, autoscaler provisions on demand
- **Draining** - existing envs continue, no new allocations on these pools, customers are notified to migrate
- **Retired** - no pools, no provisioning. Hibernated envs at this version need a cross-major-version resume to come back.

In practice: when Microsoft drops a BC major's support, we drain it within ~3 months.

## Read more

- [Architecture → images and pools](../architecture/images-and-pools.md) - why the matrix has the shape it has
- [`bcdock artifacts list`](../cli/reference/bcdock_artifacts_list.md) - full flag reference for the live query
- [Reference → limitations](limitations.md) - what BCDock won't do regardless of version
