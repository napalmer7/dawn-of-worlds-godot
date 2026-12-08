$ErrorActionPreference = 'Stop'
$projectPath = Split-Path -Parent $PSScriptRoot
$runner = Join-Path $projectPath 'scripts/ci/verify_project.ps1'
if (-not (Test-Path -LiteralPath $runner)) {
    Write-Output 'CI runner tests: 1 checks, 1 failures (strict runner missing)'
    exit 1
}
$fixture = Join-Path $projectPath ('.godot/ci-runner-tests-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $fixture | Out-Null
$engineScript = Join-Path $fixture 'engine.ps1'
$engineCommand = Join-Path $fixture 'engine.cmd'
$pwshExecutable = (Get-Process -Id $PID).Path
@'
if ($args -contains '--version') {
    if ($env:CI_FAKE_ENGINE_MODE -eq 'wrong-version') { '4.3.stable.mock' } else { '4.7.2.stable.mock' }
    exit 0
}
if ($env:DAWN_TEST_RUN -ne '1') { 'ERROR: missing test isolation'; exit 1 }
if ($args -contains '--editor') {
    switch ($env:CI_FAKE_ENGINE_MODE) {
        'import-script-error' { 'SCRIPT ERROR: fake import error'; exit 0 }
        'import-error' { 'ERROR: fake import error'; exit 0 }
        'import-exit' { exit 7 }
    }
    'Imported project.'
    exit 0
}
switch ($env:CI_FAKE_ENGINE_MODE) {
    'suite-error' { 'SCRIPT ERROR: fake suite error'; 'Mock tests: 1 checks, 0 failures'; exit 0 }
    'suite-missing' { 'No completion line'; exit 0 }
    'suite-exit' { 'Mock tests: 1 checks, 0 failures'; exit 7 }
}
'Mock tests: 1 checks, 0 failures'
exit 0
'@ | Set-Content -LiteralPath $engineScript
("@echo off`r`n`"" + $pwshExecutable + "`" -NoProfile -File `"" + $engineScript + "`" %*`r`nexit /b %ERRORLEVEL%`r`n") | Set-Content -LiteralPath $engineCommand
$originalMode = $env:CI_FAKE_ENGINE_MODE
$checks = 0
$failures = 0
try {
    foreach ($mode in @('success', 'wrong-version', 'import-script-error', 'import-error', 'import-exit', 'suite-error', 'suite-missing', 'suite-exit')) {
        $env:CI_FAKE_ENGINE_MODE = $mode
        $output = & $pwshExecutable -NoProfile -File $runner -GodotExecutable $engineCommand 2>&1 | Out-String
        $result = $LASTEXITCODE
        $checks++
        if (($mode -eq 'success' -and $result -ne 0) -or ($mode -ne 'success' -and $result -eq 0)) {
            $failures++
            Write-Output ("FAIL: mode {0}, exit {1}`n{2}" -f $mode, $result, $output)
        }
    }
} finally { $env:CI_FAKE_ENGINE_MODE = $originalMode }
Write-Output ("CI runner tests: {0} checks, {1} failures" -f $checks, $failures)
exit $(if ($failures) { 1 } else { 0 })
