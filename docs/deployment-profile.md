# Fixed deployment selection / 固定部署组合

The default one-line bootstrap selects an immutable installer commit and verifies
its ZIP SHA256 before unpacking. It then validates the bundled
`releases/0.1.88-deployment.json` before querying Docker, stopping services or
replacing installed configuration. The installed `install-source.json` records
the selected installer commit, archive checksum, profile and runtime source.

This installer-owned deployment profile is based on anonymous registry inspection
and the Trader source tree. It is **not a transcription of the GitHub Release
manifest attachment**. It fixes the ten core Trader image digests, the independent
local-tools image digest and the broker-adapters commit/archive checksum. The
runtime remains release **0.1.88**, source
`f29edfff932a2a90e1c03bbce89694f2ff81d103`; later fixes on `main` are not present in
these existing runtime images. No new image or Release is published by this change.

The profile does not fix Redis/MariaDB tags, optional IB Gateway and broker
dependencies, optional Studio connectors/copilot, Agent/provider packages,
installer Python bootstrap, the host OS/Docker engine, credentials or user data.
It does not claim a completely byte-reproducible environment. Full installation,
upgrade and trading acceptance remain separate and are currently deferred.

## Selection and updates

Use the current remote one-line bootstrap in the README to select the current
stable installer/profile, adding `installer --update` for an existing install.
Running the installed `bash scripts/install.sh --update` instead reuses that
installation's recorded fixed installer selection. The remote bootstrap is the
explicit path to a newer published deployment profile.

For development, explicitly select a moving source/image channel:

```sh
ATI_INSTALL_CHANNEL=development bash -c "$(curl -fsSL https://raw.githubusercontent.com/winglight/algo-trader-ib/main/scripts/install.sh)"
```

`ATI_INSTALL_CHANNEL=custom` retains the release profile as a base and permits
explicit overrides. An existing explicit override such as `ATI_UPDATE_IMAGE_TAG`,
`ATI_FRONTEND_IMAGE_OVERRIDE`, `ATI_LOCAL_TOOLS_IMAGE` or `ATI_PUBLIC_ARCHIVE_URL`
also selects and prints **CUSTOM** when no channel was specified. Explicit
`ATI_INSTALL_CHANNEL=release` rejects conflicting overrides.

Image precedence is explicit per-service reference (the frontend legacy override
has highest priority), then an explicit `ATI_UPDATE_IMAGE_TAG`, then the profile.
Source archive overrides must supply their own checksum to remain verified; they
never inherit an unrelated checksum. `ATI_INSTALLER_REF` selects a full installer
commit with `ATI_PUBLIC_ARCHIVE_SHA256`. A custom archive URL and checksum remain
available through `ATI_PUBLIC_ARCHIVE_URL` / `ATI_PUBLIC_ARCHIVE_SHA256`.

Use `python3 scripts/release_profile.py check` for a read-only profile validation.
An explicit local `ATI_DEPLOYMENT_PROFILE` may be supplied in custom mode, with
`ATI_DEPLOYMENT_PROFILE_SHA256` to require a particular checksum. This does not
publish that profile as a release or bypass image/source validation.
Before an update replaces any files, an explicitly selected profile is copied
into the candidate installation and validated there. The installed record keeps
that profile's relative path and checksum, so setup and later standalone tools
read the same content even if the original file was relative or inside the old
installation. A local installed `--update` carries that saved custom profile
forward when no new profile/source is selected. Explicit `ATI_INSTALL_CHANNEL=release`
resets the runtime selection to the bundled release profile; the current remote
bootstrap selects the newer stable installer/profile rather than inheriting the
old custom selection.

默认安装固定安装器提交并核验归档，再校验部署组合。已安装目录中的本地更新命令
复用记录的组合；要选择更新的稳定组合，请重新使用 README 的远程安装命令并加
`installer --update`。开发或自定义覆盖会明确标记，不能冒充固定发布。当前锁仍指向
既有 0.1.88 镜像，不包含之后合入 `main` 的修复，也不代表安装或交易验收完成。
