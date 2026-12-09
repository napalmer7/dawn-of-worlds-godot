param([string]$GodotExecutable = 'godot')

$ErrorActionPreference = 'Stop'
$projectPath = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$logDirectory = Join-Path $projectPath '.godot/ci-logs'
$userDirectory = Join-Path $projectPath '.godot/ci-user-data'
New-Item -ItemType Directory -Force -Path $logDirectory, $userDirectory | Out-Null
$originalAppData = $env:APPDATA
$originalTestFlag = $env:DAWN_TEST_RUN
try {
    $env:APPDATA = $userDirectory
    $env:DAWN_TEST_RUN = '1'
    $version = & $GodotExecutable --version 2>&1 | Out-String
    $result = $LASTEXITCODE
    Write-Output $version
    if ($result -ne 0 -or $version.Trim() -notmatch '^4\.7\.2\.stable\.') {
        throw 'Verification requires Godot 4.7.2 stable.'
    }
    $logPath = Join-Path $logDirectory 'editor-import.log'
    $output = & $GodotExecutable --headless --path $projectPath --editor --import --log-file $logPath 2>&1 | Out-String
    $result = $LASTEXITCODE
    Write-Output $output
    $output | Set-Content -LiteralPath (Join-Path $logDirectory 'editor-output.log')
    if ($result -ne 0 -or $output -match '(?m)^(SCRIPT ERROR:|ERROR:)') {
        throw 'Godot editor/import verification failed; see editor logs.'
    }
    & (Join-Path $projectPath 'tests/run_tests.ps1') -GodotExecutable $GodotExecutable
    if ($LASTEXITCODE -ne 0) { throw 'Regression suites failed.' }
} finally {
    $env:APPDATA = $originalAppData
    $env:DAWN_TEST_RUN = $originalTestFlag
}
