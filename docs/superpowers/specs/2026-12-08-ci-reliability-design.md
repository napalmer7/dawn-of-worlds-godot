# Reliable CI

Accepted recommendation: pin the tested Godot 4.7.2 and enforce the full regression suite. Use windows-latest and PowerShell to match local validation and test isolation. Download the official Windows archive; verify published SHA256 `731980f9608d61333e5baf54a2ef17210acc7a538446c0cb9969f002aca1e953` (official release API checked December 8).

A strict runner verifies engine version, headless editor/import exit and error output, then calls tests/run_tests.ps1. Godot's zero-exit script errors must fail verification. Upload logs even on failure; read-only repository permission, bounded job time, manual workflow dispatch. Child-process fake-engine tests cover success, wrong version, import errors, nonzero native exits and missing/failed suite completion. No live GitHub execution is claimed until published and observed.

Preserve editor-generated documentation import files locally; mark screenshot directory ignored by Godot and ignore its generated import sidecars in Git. Do not change game settings.
