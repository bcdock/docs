# Runs this repo's AL-Go builds on BCDock (https://docs.bcdock.io/guides/al-go/).
# AL-Go calls this file at the start of its build. It installs the BCDock CLI and loads the build
# steps that ship inside it. To read them: bcdock al-go export --out <folder>
$ErrorActionPreference = 'Stop'
npm install --global --silent @bcdock/cli | Out-Host
if ($LASTEXITCODE -ne 0) { throw 'BCDock: could not install the BCDock CLI (npm install --global @bcdock/cli).' }
$bcdockScripts = Join-Path ([IO.Path]::GetTempPath()) 'bcdock-al-go'
bcdock al-go export --out $bcdockScripts
if ($LASTEXITCODE -ne 0) { throw 'BCDock: this BCDock CLI has no AL-Go support. It needs a newer version.' }
. (Join-Path $bcdockScripts 'Start.ps1')
