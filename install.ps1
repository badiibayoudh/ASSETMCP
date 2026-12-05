$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $false

$Root = $PSScriptRoot
$Venv = Join-Path $Root ".venv"
$VenvPython = Join-Path $Venv "Scripts\python.exe"
$PythonProbe = @'
import sys
if sys.implementation.name != 'cpython' or sys.version_info[:2] != (3, 12):
    sys.exit(1)
print(sys.executable)
'@

function Get-Python312Path($Executable, [string[]]$Arguments = @()) {
  try {
    $Path = & $Executable @Arguments -I -c $PythonProbe 2>$null
    if ($LASTEXITCODE -eq 0 -and $Path -and (Test-Path -LiteralPath $Path -PathType Leaf)) {
      return $Path
    }
  } catch {
    Write-Verbose "Could not use $Executable to find Python 3.12. $_"
  }
}

function Invoke-InstallStep($Failure, $Executable, [string[]]$Arguments) {
  & $Executable @Arguments
  if ($LASTEXITCODE -ne 0) {
    throw "$Failure (exit code $LASTEXITCODE)."
  }
}

function Find-Python312 {
  $Launcher = Get-Command py.exe -CommandType Application -ErrorAction SilentlyContinue
  if ($Launcher) {
    $Path = Get-Python312Path $Launcher.Source @("-3.12")
    if ($Path) { return $Path }
  }

  foreach ($Name in "python3.12.exe", "python.exe") {
    $Command = Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue
    if ($Command) {
      $Path = Get-Python312Path $Command.Source
      if ($Path) { return $Path }
    }
  }

  $Uv = Get-Command uv.exe -CommandType Application -ErrorAction SilentlyContinue
  if (-not $Uv) {
    throw "Python 3.12 is required. Install Python 3.12 or install uv, then rerun install.ps1."
  }

  Write-Host "Finding or downloading Python 3.12 with uv..."
  Invoke-InstallStep "Could not install Python 3.12 with uv" $Uv.Source @("python", "install", "3.12", "--no-bin", "--no-registry")
  $Path = & $Uv.Source python find --system --no-project --managed-python --no-python-downloads cpython@3.12
  if ($LASTEXITCODE -ne 0 -or -not $Path) {
    throw "Could not locate the Python 3.12 installed by uv."
  }
  return $Path
}

if (-not ((Test-Path -LiteralPath (Join-Path $Venv "pyvenv.cfg") -PathType Leaf) -and (Get-Python312Path $VenvPython))) {
  $Python = Find-Python312
  if (Test-Path -LiteralPath $Venv) {
    $BackupName = ".venv-backup-$(Get-Date -Format 'yyyyMMdd-HHmmssfff')"
    Rename-Item -LiteralPath $Venv -NewName $BackupName
    Write-Host "Previous virtual environment moved to $BackupName."
  }

  Invoke-InstallStep "Could not create the Python 3.12 virtual environment" $Python @("-I", "-m", "venv", $Venv)
}

Write-Host "Installing ASSETMCP with Python 3.12..."
Invoke-InstallStep "Could not prepare pip" $VenvPython @("-I", "-m", "ensurepip")
Invoke-InstallStep "Could not install ASSETMCP" $VenvPython @("-I", "-m", "pip", "install", "--only-binary=inflate64,pybcj", "-e", $Root)
Invoke-InstallStep "ASSETMCP dependency check failed" $VenvPython @("-I", "-m", "pip", "check")
Invoke-InstallStep "ASSETMCP server import failed" $VenvPython @("-I", "-c", "import assetmcp.server")

Write-Host "ASSETMCP installed."
Write-Host "Run with: $Root\run_assetmcp.ps1"
