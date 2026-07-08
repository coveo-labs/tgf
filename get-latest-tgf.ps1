$ErrorActionPreference = "Stop" #Make all errors terminating

# This script uses Powershell 7 features. Make sure we are running in Powershell 7.
if ($PSVersionTable.PSVersion.Major -lt 7) {
    Write-Host "The tgf install script requires PowerShell 7 or higher. Please install PowerShell 7 and try again."
    Exit 1
}

# JFrog Artifactory configuration
$JfrogRepo = if ($env:TGF_JFROG_REPO) { $env:TGF_JFROG_REPO } else { "devtooling-tgf-prod" }

# Verify jf CLI is available (required for authenticated access to JFrog)
if (-not (Get-Command "jf" -ErrorAction SilentlyContinue)) {
    Write-Host "Error: The 'jf' CLI is required for authenticated access to JFrog Artifactory."
    Write-Host "Consult our JFrog documentation https://devportal.dep.cloud.coveo.com/docs/default/component/jfrog/usage-guide/getting-started/ to get started."
    Exit 1
}

try {
    # Query the JFrog folder property to get the latest version
    $propsJson = jf rt curl --silent "/api/storage/$JfrogRepo-local/tgf?properties=latest.version" 2>$null
    $props = $propsJson | ConvertFrom-Json
    $LATEST_VERSION = $props.properties.'latest.version'[0].Trim()
    if (-not $LATEST_VERSION) {
        throw "Property not found"
    }
    Write-Host "- tgf version (latest):" $LATEST_VERSION
} catch {
    Write-Host "Error fetching latest version from JFrog ($JfrogRepo/tgf property: latest.version)"
    Exit 1
}

$ZipFile = "tgf.zip"
$TempTgfFolder = "tgf_unzipped"
$TempTgfPath = Join-Path -Path $TempTgfFolder -ChildPath "tgf.exe"

$AssetName = "tgf_$($LATEST_VERSION)_windows_64-bits.zip"

Write-Host "Installing: tgf v$($LATEST_VERSION)"
jf rt dl "$JfrogRepo-local/tgf/$LATEST_VERSION/$AssetName" --flat
Rename-Item -Path $AssetName -NewName $ZipFile
Expand-Archive -Path $ZipFile -DestinationPath $TempTgfFolder

$Destination = if ([string]::IsNullOrWhiteSpace(${env:TGF_PATH})) { "." } else { $ExecutionContext.InvokeCommand.ExpandString(${env:TGF_PATH}) }
Write-Host "Copying executable to $($Destination)"
Copy-Item $TempTgfPath -Destination $Destination -Force

Write-Host "Cleaning up..."
Remove-Item $ZipFile
Remove-Item $TempTgfFolder -Recurse
Write-Host "Installation is completed!"
Write-Host "Make sure to add tgf to your path."
