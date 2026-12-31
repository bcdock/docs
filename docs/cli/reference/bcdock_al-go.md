---
title: bcdock al-go
---

## bcdock al-go

Run AL-Go for GitHub builds on BCDock

### Synopsis

Support for running AL-Go for GitHub builds on BCDock environments.
The setup guide is https://docs.bcdock.io/guides/al-go/.

Exit codes:
  0   ok
  1   general error

### Examples

```
  bcdock al-go export --out ./bcdock-al-go
```

### Options

```
  -h, --help   help for al-go
```

### Options inherited from parent commands

```
      --api-url string     API base URL (env: BCDOCK_API_URL)
      --no-color           Disable colored output
  -o, --output string      Output format: table, json, csv (default "table")
  -q, --quiet              Suppress non-essential output
      --timeout duration   Request timeout (default 30s)
      --token string       API token (env: BCDOCK_TOKEN)
```

### SEE ALSO

* [bcdock](bcdock.md)	 - BCDock CLI - manage Business Central environments
* [bcdock al-go export](bcdock_al-go_export.md)	 - Write the AL-Go build scripts to a folder

