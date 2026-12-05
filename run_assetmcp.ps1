$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
$Python = Join-Path $Root ".venv\Scripts\python.exe"

if (-not (Test-Path -LiteralPath $Python -PathType Leaf)) {
  throw "Missing virtual environment. Run $Root\install.ps1 first."
}

& $Python -m assetmcp.server
exit $LASTEXITCODE
