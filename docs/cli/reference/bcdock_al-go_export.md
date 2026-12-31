---
title: bcdock al-go export
---

## bcdock al-go export

Write the AL-Go build scripts to a folder

### Synopsis

Write the PowerShell scripts that run an AL-Go for GitHub build on a BCDock
environment to a folder. They ship inside the CLI, so they always match its
version. The BCDock file in your repo's .AL-Go folder calls this during a
build; run it yourself to read the scripts.

Files of the same name in the folder are replaced. This command never checks
auth or calls the API.

Exit codes:
  0   ok
  1   general error (the folder cannot be written)

```
bcdock al-go export [flags]
```

### Examples

```
  bcdock al-go export --out ./bcdock-al-go
```

### Options

```
  -h, --help         help for export
      --out string   Folder to write the scripts to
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

* [bcdock al-go](bcdock_al-go.md)	 - Run AL-Go for GitHub builds on BCDock

