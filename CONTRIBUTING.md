# Contributing to the installer / 安装器贡献指南

This repository owns the ATI Trading System bootstrap, Compose configuration,
local tool launchers and optional connector installation. Keep fixes scoped to
those entry points; shared execution algorithms belong in their owning SDK or
runtime repository.

Use a feature branch and a pull request to `main`. Explain the installation or
upgrade problem, the resulting behavior, and the focused checks you ran. Keep
local trading, research and Agent component choices independent. An installer
change must not create trades, research tasks or user market-data downloads.

## Checks

The existing installer regression checks cover file permissions, failure before
mutation, configuration backup scope, and component selection:

```sh
python -m pip install pytest
bash -n setup_and_run.sh scripts/install.sh scripts/install_local_tools.sh
python -m pytest -q tests/test_installer_permissions.py tests/test_installer_fail_fast.py tests/test_installer_env_backup_scope.py tests/test_component_modes.py
python -m pytest -q tests/test_release_profile.py tests/test_local_tools_packaging.py
```

These tests use temporary files and mocked external commands. They do not certify
a full Docker installation, upgrade, broker connection or trading session. Run
full deployment acceptance only with explicit authorization and an isolated
environment. A deployment profile must identify what it pins and what remains
outside its scope; never label source-only fixes as already-published images.

## Reports and licensing

Use GitHub Issues for ordinary installer bugs. Include the installer commit,
deployment profile, operating system, architecture and sanitized command output.
Remove credentials, account identifiers, private strategies and user data. Send
security issues privately using [SECURITY.md](SECURITY.md).

Contributions to ATI-owned code remain under [LICENSE](LICENSE), with the
[Chinese explanation](LICENSE.zh-CN.md). Preserve notices and licenses for
third-party dependencies, separately licensed components and historical versions.
Do not copy private Studio services or internal documentation into this repository.

请通过功能分支和 PR 提交安装器改动，说明问题、行为变化与实际验证范围。普通问题
附脱敏日志；安全问题走私密报告渠道。请保留独立组件和第三方的原有许可，不把脚本
单测或源码修复描述成完整安装、升级或交易验收已通过。
