param([string]$GodotExecutable = 'godot')

$ErrorActionPreference = 'Stop'
$projectPath = Split-Path -Parent $PSScriptRoot
$testDataPath = Join-Path $projectPath '.godot/session-test-data'
$originalAppData = $env:APPDATA
$originalTestFlag = $env:DAWN_TEST_RUN
try {
    New-Item -ItemType Directory -Force -Path $testDataPath | Out-Null
    $env:APPDATA = $testDataPath
    $env:DAWN_TEST_RUN = '1'
    foreach ($suite in @('test_sessions', 'test_gameplay_ui', 'test_civilizations', 'test_geopolitics', 'test_npc_actions', 'test_research', 'test_armies', 'test_catastrophes', 'test_orders', 'test_miracles', 'test_avatars', 'test_evolution', 'test_synthesis', 'test_pantheons', 'test_learning', 'test_warfare_tree', 'test_arcane_tree', 'test_browsers', 'test_knowledge_tree', 'test_agriculture_naval')) {
        $logPath = Join-Path $testDataPath ($suite + '.log')
        $output = & $GodotExecutable --headless --path $projectPath --log-file $logPath --script "res://tests/$suite.gd" 2>&1 | Out-String
        $result = $LASTEXITCODE
        Write-Output $output
        # Godot can report script errors and still exit zero; require completion too.
        if ($result -ne 0 -or $output -match '(?m)^(SCRIPT ERROR:|ERROR:)' -or $output -notmatch 'tests: \d+ checks, 0 failures') {
            exit 1
        }
    }
} finally {
    $env:APPDATA = $originalAppData
    $env:DAWN_TEST_RUN = $originalTestFlag
}
