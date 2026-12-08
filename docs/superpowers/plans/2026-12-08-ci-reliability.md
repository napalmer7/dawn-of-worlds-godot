# CI reliability plan

Inline implementation then independent whole-batch review. Base merged main d4f5200, branch codex/ci-and-knowledge. User accepted CI then Knowledge and subsequently requested the connected trees replace the standard Research tier list.

- [x] Red tests/test_ci_runner.ps1 runner-presence and child-engine failure contract.
- [x] Add scripts/ci/verify_project.ps1; replace permissive workflow with Windows, pinned official engine/checksum, strict import/full tests and always-uploaded logs.
- [x] Verify fake failure cases and actual engine/full suites. Record evidence and preserve documentation import sidecars.

Review focus: zero-exit errors, missing completion, wrong version, native nonzero exit, isolation/environment restoration and useful logs. No masked failures or moving engine version.

Verification: strict Godot4.7.2 editor/import and all19 suites completed cleanly:1,507 checks/0 failures. Fake-engine CI contract:8 checks/0 failures. All five Research disciplines rendered and inspected at1280×720 and800×480; screenshots under docs/screenshots/research-*. Independent review found one browser naming regression, reproduced red then fixed with a40/0 browser suite. Added NPC Knowledge culture/fallback/disabled-priority tests; fixed focus teardown and bounded long realm labels. Primary progress/effects survive Save/Load/Continue. No project.godot change. Final local commit on codex/ci-and-knowledge; remote workflow remains unobserved until submission.
