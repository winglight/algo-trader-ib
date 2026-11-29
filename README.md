# ATI Trading System · Local Installation

Product names: **ATI Trading System** (English) / **ATI交易系统** (Chinese). Cloud Studio is a separate product: ATI Strategy Studio / ATI策略研究. Local Runtime and SDK identify components.

[中文说明](README_cn.md)

ATI Local Runtime is the local runtime package for ATI Trading System. It runs the trading console, API, account, orders, market data, risk, audit, screeners, and strategy spec services as a Docker Compose environment on your own machine or server.

Official website: [ati.broyustudio.com](https://ati.broyustudio.com)
Membership and product page: [ati.broyustudio.com](https://ati.broyustudio.com)
Cloud Strategy Studio: [ati-studio.broyustudio.com](https://ati-studio.broyustudio.com)
Local trading system demo: [ati-trading.broyustudio.com](https://ati-trading.broyustudio.com)

Open-source Broker adapters: [winglight/algo-trader-broker-adapters](https://github.com/winglight/algo-trader-broker-adapters)

Use the local runtime for your own trading environment and local validation. Use Cloud Strategy Studio for hosted workflow design, trial access, and future subscription features.

Trading runs locally in Docker. Choose Trading and Sim, then sign in with the local account. Studio pairing is optional. Eligible accounts can claim one **14-day Studio trial with zero included credits**. Watchdog and ATI Options are distributed separately. Use release images that include standalone local access.

![ATI Local Runtime](images/screenshot_en.png)

## License

ATI-owned code in this installer repository is available under the [ATI Source Available License 1.0](LICENSE), with a [Chinese explanation](LICENSE.zh-CN.md). Personal learning, modification, research and trading with your own funds in your own accounts are free, including profits from that trading. Institutional production use, operating accounts or services for others, white-label products, commercial embedding and commercial redistribution require separate written authorization.

This is **source-available with commercial-use restrictions**, not an OSI-approved open source license. The license permits noncommercial sharing under its stated conditions. Separately licensed components, including the Apache-licensed broker adapters, and previously licensed versions retain their own terms. Your independently created strategies and data remain yours.

This repository's license does not automatically license the images or other components it installs. Consult each component's accompanying license and the release scope. Studio subscriptions, credits, paid modules and updates have separate terms. Contact [official support](https://ati.broyustudio.com/support) for commercial authorization.

## Features

- Local trading console at `http://127.0.0.1:5173`.
- Broker profiles: `sim`, `ibkr_paper`, `alpaca_paper`, the unified `ccxt_crypto` profile for guarded OKX Demo Spot and USDT perpetual trading, and the built-in controlled `projectx_topstep` profile; `sim` is always installed and multiple profiles may be enabled together.
- Core runtime services: API, account, orders, market data, risk, audit, screeners, and strategy spec.
- Local persistence: `.env`, `middle/.env`, `data/`, and `logs/` stay on your machine.
- Backend docs/redoc/openapi routes are disabled by default, and backend, Redis, and MariaDB ports are not published to the host by default.

![PnL Calendar](images/pnl-calendar.png)

## One-Line Install

Copy this line into your terminal:

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/winglight/algo-trader-ib/main/scripts/install.sh)"
```

For source builds, follow the [Trader build guide](https://github.com/winglight/algo-trader#build-the-docker-images-from-source), then run `./setup_and_run.sh --local-images local --components trading` from the installer checkout.

### Install by operating system

#### Windows (with WSL)

Run the installer in a WSL Linux terminal, not directly in PowerShell or Command
Prompt. If WSL is not installed, open PowerShell as Administrator and run:

```powershell
wsl --install
```

Restart Windows when prompted, open the installed Linux distribution (normally
Ubuntu by default), and complete its first-run setup. Then run the one-line
installer above in that WSL terminal. The installer checks its dependencies
inside WSL. If Docker is not ready, it installs and starts Docker using the Linux
installation path and may ask for the WSL user's `sudo` password. The default
installation directory is `~/ati-local-runtime` in the WSL user's home directory.

#### macOS

Manually installing Docker Desktop from the
[Docker website](https://www.docker.com/products/docker-desktop/) is recommended.
Start Docker Desktop, wait for the Docker Engine to become ready, and then run
the one-line installer above in Terminal. The script checks `docker compose` and
the Docker Engine. If Docker is missing, it can attempt a Docker Desktop
installation through Homebrew, but manual installation makes the first launch,
permission prompts, and system settings easier to complete. The default
installation directory is `~/ati-local-runtime`.

#### Linux

Run the one-line installer above directly in a Linux terminal. When Docker is not
available, the script automatically installs Docker Engine and the Compose plugin
and starts Docker on supported `apt-get`, `dnf`, or `yum` systems. Installing
system packages requires root access or `sudo`. If Docker group access has not
taken effect after installation, run `newgrp docker` or log in again, then rerun
the one-line installer. The default installation directory is
`~/ati-local-runtime`.

On every platform, the script downloads the fixed installer archive selected by the current stable profile, checks
runtime dependencies, interactively creates or preserves configuration, pulls
the images and adapter plugins required by the selection, and creates the local
services with Docker Compose.

The installer automatically generates the Redis, MariaDB, web login, and IB
Gateway VNC passwords and writes them to `.env` or `middle/.env` with mode
`0600`. Existing non-empty passwords are preserved when the installer is rerun
or an installation is updated.

Interactive installation asks only for the enabled and initial adapters and the
credentials required by the selected broker adapters:

- If IBKR is enabled: IBKR Paper username and password
- If Alpaca is enabled: Alpaca Paper API key, secret, and `iex`/`sip` data feed
- If OKX Demo Spot + USDT Perpetual is enabled: OKX Demo API key, secret, and passphrase
- If ProjectX/Topstep is enabled: choose local `dry_run` or provider `read_only`; read-only additionally requires an HTTPS API base URL, username, API key, and exact account selector

After installation, open:

```text
http://127.0.0.1:5173
```

Default username:

```text
ati-local-user
```

Read `ADMIN_PASSWORD` from `.env` for the web login password.

### Updating

Rerun the one-line installer in the same environment used for the initial
installation and append `installer --update`. Windows users must continue to run
it in the WSL terminal; macOS and Linux users run it in their respective
terminals.

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/winglight/algo-trader-ib/main/scripts/install.sh)" installer --update
```

Both update confirmations default to yes, so pressing Enter continues. The
updater verifies the fixed installer archive and deployment profile,
pulls the selected image digests from GHCR, and verifies the fixed adapter source. Before starting the
updated application, it writes a complete logical MariaDB backup to the sibling
directory `ati-local-runtime-backups/update-<UTC timestamp>/` as
`all-databases.sql.gz`.

The updater preserves `.env`, `middle/.env`, `data`, `logs`, `strategies`, and
`middle/data` while replacing installer files. The local application enters
maintenance downtime while Redis and MariaDB remain online for the backup;
services are restored automatically when the update completes. A backup failure
aborts application startup; the application may already be stopped for file
replacement. The updater checks the installation and backup filesystems before
stopping services (at least 1024 MiB free by default; `ATI_UPDATE_MIN_FREE_MB`
sets this safety floor, not a database size estimate). Backups are streamed
through gzip and verified before `BACKUP_COMPLETE` is written. Historical
backups are retained; compress or move them when space is low. To restore SQL,
decompress with `gzip -dc all-databases.sql.gz` before feeding it to MariaDB.

An options installation checks an older schema before stopping services or
replacing files. The target SQL must retain the option tables and declare
`ATI_OPTIONS_SCHEMA_VERSION: 1` or later. Otherwise the installed guard reads
the current database in the current Orders container. Unfinished rounds,
orders, reservations, native/owned option positions, delivery positions or
unresolved evidence block the downgrade. Risk and Options must both report
new entry paused, with fresh reconciled Account evidence, before a flat
installation can proceed. A rejected or unavailable check preserves the
running services and files. No automatic rollback or position liquidation is
performed. Image/version compatibility remains part of release validation.

Use `ATI_UPDATE_IMAGE_TAG=<image-version>` to pin the update and
`ATI_PUBLIC_ARCHIVE_URL` to select the matching installer archive. Match the
image tag, digest, and schema against the release notes. Preserve the current
data and update backup before reverting. Verify any database restoration in a
separate MariaDB instance with the matching software version first.

Unattended updates additionally require `--non-interactive` and
`ATI_ALLOW_UPDATE=1`. The installer also checks for `unzip` and, when it is
missing, installs it through the available `apt-get`, `dnf`, `yum`, or `apk`
package manager. Non-root users need `sudo` for this step.

## Broker Profiles

`sim` is always enabled and requires no broker account. The official Broker Runner image contains one guarded `ccxt_crypto` profile that owns both the `BTC/USDT`, `ETH/USDT` Spot context and the `BTC/USDT:USDT`, `ETH/USDT:USDT` USDT-linear perpetual context. The public installer configures both contexts with separate execution/market-data targets and isolated runtime state. Perpetual trading is fixed to one-way position mode, isolated margin, and 2x leverage. The profile remains OKX Demo only: production, transfers, withdrawals, and implicit provider fallback are not enabled.

`projectx_topstep` is built into the official Broker Runner image and is selectable only in two public modes. `dry_run` keeps orders, fills, positions, and account state local and uses local market data. `read_only` authenticates to the configured ProjectX/Topstep provider to observe the selected account, positions, orders, trades, and MNQ market data, but exposes no provider order mutations. The public installer always writes `LIVE=false`, `PROVIDER_API_ACTIVATION_ENABLED=false`, `LOCAL_PERSONAL_DEVICE_ATTESTED=false`, and `REMOTE_EXECUTION=false`; it rejects `provider_api` mode. Selecting this profile therefore does not authorize, submit, cancel, modify, or close provider orders.

IBKR remains a deployment-managed singleton: the web UI cannot add a second IB account or rewrite Gateway credentials. To replace the configured IBKR Paper account, stop strategy activity and run `./scripts/reconfigure_ib_account.sh` from this directory on the host. The script acquires the trading gate, verifies that strategies/orders/positions are clear, backs up both env files and the secret-free Profile projection, rebuilds the single Gateway and dependent services, verifies the expected account plus its first fund snapshot, and rebinds the deployment Profile. On failure it restores the old configuration; if the old account cannot be reverified, it deliberately leaves the trading gate in place for manual recovery.

After `ibkr_paper` or `alpaca_paper` is selected, the installer downloads, verifies, and installs that plugin into the persistent `data/broker-plugins/` directory. It neither modifies the official image nor builds a business-service image on the user's machine. `ibkr_paper` also starts the `ib-gateway` profile from `middle/docker-compose.yml`.

Plugin preparation, activation, cleanup, and the shared-network marker use the
current user's filesystem permissions, without sudo. If an older installation
has inaccessible administrator-owned files, installation stops with the failing
operation; its owner/administrator must resolve access before retrying. IB Gateway
can separately require settings ownership `1000:1000` for its container. This
operation explains its scope and asks for confirmation before local administrator
authentication; non-interactive runs fail clearly when that privilege is needed.
The installer also creates `data/connector/` as the nested Docker bind-mount
target before starting application containers. Connector files remain in
`ATI_ENVIRONMENT_DIR/trading` and are mounted read-only at `/app/data/connector`.

The public source code, capability boundaries, and development documentation for
`ibkr_paper`, `alpaca_paper`, and `ccxt_crypto` are available in the
[Broker adapters repository](https://github.com/winglight/algo-trader-broker-adapters).
ProjectX is a built-in controlled profile in the
[ATI Local Runtime source repository](https://github.com/winglight/algo-trader), not a separately installed adapter package.

Choose the initial Adapter profile during installation. The standalone distribution leaves Web-based profile switching and automated IB Gateway recovery to deployments with separately managed operations.

Non-interactive installation generates service passwords automatically. Broker
adapter secrets must be supplied through files with mode `0600` or `0400`.
Service password file options remain available as explicit overrides:

```bash
./setup_and_run.sh --non-interactive \
  --enabled-adapters sim,alpaca_paper \
  --initial-adapter alpaca_paper \
  --alpaca-data-feed iex \
  --redis-password-file /secure/redis \
  --mariadb-password-file /secure/mariadb \
  --admin-password-file /secure/web \
  --alpaca-api-key-id-file /secure/alpaca-key \
  --alpaca-secret-key-file /secure/alpaca-secret
```

For unattended OKX Demo installation, select `ccxt_crypto` and provide all three
credential files:

```bash
./setup_and_run.sh --non-interactive \
  --enabled-adapters sim,ccxt_crypto \
  --initial-adapter ccxt_crypto \
  --okx-api-key-file /secure/okx-key \
  --okx-secret-key-file /secure/okx-secret \
  --okx-passphrase-file /secure/okx-passphrase
```

Plaintext credential arguments are rejected. Add `--dry-run` to validate candidate configuration without committing env files or starting containers.

ProjectX local dry-run needs no provider credentials:

```bash
./setup_and_run.sh --non-interactive \
  --enabled-adapters sim,projectx_topstep \
  --initial-adapter projectx_topstep \
  --projectx-mode dry_run \
  --dry-run
```

ProjectX provider read-only requires permission-controlled credential files. The
API base URL is configuration rather than a secret, but it must use HTTPS:

```bash
./setup_and_run.sh --non-interactive \
  --enabled-adapters sim,projectx_topstep \
  --initial-adapter projectx_topstep \
  --projectx-mode read_only \
  --projectx-api-base-url https://provider.example \
  --projectx-username-file /secure/projectx-username \
  --projectx-api-key-file /secure/projectx-api-key \
  --projectx-account-file /secure/projectx-account \
  --dry-run
```

Replace the example URL with the ProjectX API endpoint authorized for your account. `--dry-run` here validates installer configuration; it is distinct from the adapter's local `dry_run` execution mode.

## Operations

```bash
docker compose ps
docker compose logs --tail=100 backend
```

Pause strategies and reconcile orders and positions before restarting an application
service with `docker compose restart backend`. Manage IB Gateway Paper from the
`ib` profile under `middle/`. Use `docker compose stop` for a routine shutdown and
preserve your data volumes. The web console defaults to `127.0.0.1:5173`.

Middleware is managed under `middle/`:

```bash
cd middle
docker compose ps
docker compose logs -f redis
docker compose logs -f mariadb
docker compose --profile ib logs -f ib-gateway
```

Redis stores the local installation identity, cloud authorization, and runtime
lease in a stable named volume with AOF synchronized every second. Updates reuse
the volume mounted by the existing Redis container. Do not run
`docker compose down -v` or manually delete that volume; doing so intentionally
creates a new installation fingerprint; link Studio again only if you want its integration.

## Security Boundary

- The default installer uses a fixed deployment profile; see [release selection and explicit custom/development overrides](docs/deployment-profile.md).
- The frontend is published on `127.0.0.1:5173`; backend and database ports stay on the Docker network.
- Redis, MariaDB, and backend API service ports are not published by default.
- Cloud platform, Cloud Studio, Agents, AI Model Ops, and News services are not started by default.
- The public installer installs the Screeners container, enables it for local
  administrators, and generates or
  preserves a non-empty `SCREENERS_GATEWAY_SHARED_SECRET` in
  `config/screeners_service.env`. Backend and Screeners read the flag and secret
  from that single service env file.
- Manage services with Docker Compose. Application containers do not mount the host Docker socket.
- P1/P2 source keeps local capabilities independent of Studio binding, membership expiry and connectivity; local authentication, permissions and native Risk controls remain required.
- Do not commit `.env`, `middle/.env`, `data/`, or `logs/`.

## Files

- `docker-compose.yml`: local application services.
- `middle/docker-compose.yml`: Redis, MariaDB, and optional IBKR Paper Gateway.
- `.env.example`: application configuration template.
- `config/*.env.example`: per-service configuration templates.
- `algo_trader.sql`: local database initialization SQL.

## Disclaimer

- This project is provided solely for software development, research, education,
  and simulated trading. It is not investment or trading advice, an offer or
  solicitation, a brokerage service, or a promise of returns.
- Trading and automated systems involve substantial risk, including software or
  configuration errors, network or data outages, latency, duplicate or missed
  orders, broker or third-party failures, and loss of all capital. Paper-trading
  results do not represent live-trading performance.
- You must independently verify strategies, orders, accounts, market-data
  permissions, and risk controls before submitting any order, and determine
  whether your use complies with applicable law, broker agreements, and market
  rules. Third-party names and links do not imply endorsement or warranty.
- The project and its materials are provided "as is" and "as available", without
  warranties of accuracy, completeness, availability, or fitness for a
  particular purpose. To the fullest extent permitted by law, maintainers and
  contributors are not liable for trading losses, lost profits, lost data, or
  any direct, indirect, incidental, or consequential damages arising from use
  of, or inability to use, the project.

## User Agreement

By downloading, installing, configuring, accessing, or using this project, you
agree that:

1. You have legal capacity to accept these terms and, if acting for an
   organization, authority to bind that organization.
2. You will use the project only for lawful purposes and with accounts and data
   you are authorized to access. The currently published broker adapters are
   Paper/simulation only; you must not use them for live trading or bypass
   subscriptions, licensing, risk confirmations, security controls, or other
   usage restrictions.
3. You are responsible for securing accounts, API keys, passwords, and the local
   environment, and for all results caused by your configurations, strategies,
   orders, and operations.
4. You will comply with applicable laws and with the separate agreements, fees,
   market-data licenses, and policies of Interactive Brokers, Alpaca, and other
   third parties. This project does not control their availability or behavior.
5. Copying, modification, and distribution of source code remain subject to the
   license accompanying each released component. Cloud services, membership features,
   images, or other product capabilities may be subject to separate product and
   subscription terms published with those services.
6. If you do not agree to these terms, do not download, install, access, or use
   the project, and stop any deployed services.


## Local runtime components

### Component modes
`--components research|trading|agent|all` also accepts comma-separated combinations. The new-install default is trading plus research, with Agent unselected; upgrades preserve installed components.
- **research**: SDK-native offline `LOCAL_USER` replay tools **and** the isolated Studio native research connector. No trading services are installed. The connector requires Cloud environment binding; offline tools do not.
- **trading**: existing trading services and the signed-grant TRADING connector, which does not claim research work.
- **agent**: standalone Codex or Claude Code Agent, with automatic dependencies, environment discovery, sign-in guidance, Studio linking, and background startup. Docker is required; trading and research are not prerequisites.
- **all**: both. A single RESEARCH connector owns the shared installation identity and existing trading grants; the verified prior TRADING connector is handed off, not run concurrently. Trading services, account settings and order history are not changed by that handoff.

Installation never downloads market data or asks for provider API keys. The LTB dialog only shows local coverage and instructions; run the IB, Alpaca or Databento scripts yourself with your own terminal credentials and chosen symbol/timeframe lists. Headless users use the same scripts and Markdown guide.

[Native research runtime and upgrade safety](docs/local-research-runtime.md) · [Offline replay](docs/local-user-replay.md) · [Data downloads](docs/local-data-download.md) · [下载中文说明](docs/local-data-download.zh-CN.md)

The native runtime image includes only reviewed execution files and dependencies, not Cloud management, payment or admin services. A successful installation is not a successful research task: binding, advertised capability, signed task/data integrity and execution-manifest compatibility still have to pass. Studio frozen Cloud chunks are never silently replaced by locally downloaded Parquet. Actual image-release/clean-install verification and English/Chinese recordings are separate acceptance items, not claimed completed by these source changes.


## AI / MCP（P2 源码 / P2 source）

Use **AI / MCP** in the local console to configure your own provider, connect an Agent, review tool scopes and revoke clients. Start with read/research permissions; trading and broker configuration require separate consent. The stdio bridge uses scoped credential files, with no automatic administrator login. See [setup, permissions and recovery / 配置、权限及恢复](docs/local-ai-mcp.md). These features require a reviewed P2 image; no new version is published by this documentation change.

本地控制台顶部 **AI / MCP** 统一提供自有模型配置、Agent 连接、权限目录与授权撤销。研究不能越权交易，原生风控仍生效。绑定可选，符合条件的账户首次绑定有 14 天免费会员试用，不附赠 credits。


New installations complete local setup without opening Studio binding or starting a Cloud connector. The installer prints the optional **14-day free membership trial** invitation (eligible first link, no credits). Use `--studio-connect` to connect explicitly, or `--no-studio-connect` to retain existing connectors without changing them. By default, existing connector configuration preserves its original strict update path; a marker does not prove authorization or readiness.

新安装默认不打开 Studio 绑定、不启动云连接器，先完成本地使用，并提示符合条件的账户首次绑定可获 **14 天免费会员试用，不附赠 credits**。需要连接时显式加 `--studio-connect`；`--no-studio-connect` 保留已有连接器且不修改。已有连接配置默认沿用原有严格更新流程，配置文件存在不代表授权或运行就绪。

## Optional local Agent in the one-click installer

Choose components at the same prompt: **1 trading**, **2 local backtesting**, **3 Local Agent (Codex / Claude Code)**. Enter `2` for research only, `3` for Agent only, `2,3` for research plus Agent, or `1,2,3` for all three. Research and Agent do not require trading; Agent-only requires Docker. Agent is unselected by default.

After selecting Agent, choose Codex or Claude Code and enter your ATI cloud account email. The installer verifies existing device ownership; local/public installations can have different accounts. It reuses only a matching binding and otherwise uses an independent Agent environment without overwriting the original. Confirm first-time binding in the browser while signed in with the entered email; other accounts cannot approve it. No cloud password is collected by the installer. Upgrades reuse the saved provider; switching providers keeps the ATI device binding. Only the selected CLI is installed or invoked. Agent setup builds a Docker image containing Python and the selected Codex or Claude Code CLI, reuses saved environment and login information, guides first-time browser authorization, and starts the connector in the background. A successful device heartbeat is required before reporting online. Docker Compose manages its lifecycle. No host Agent virtualenv, CLI installation, LaunchAgent, systemd unit, or detached daemon is created.

Existing installations keep their components on update. `--components agent` installs only Agent; combinations such as `research,agent` are accepted. Legacy `all` remains research plus trading; use `all,agent` for all three. `--no-studio-connect` explicitly skips connection and startup. No strategy or trading task is created by installation.

After online confirmation, reopen Studio Execution settings and select Agent and research devices independently. See the [local setup guide](https://ati.broyustudio.com/local-runtime#local-environment-setup).

Automation may specify `--agent-provider codex` or `--agent-provider claude`. Without this flag, interactive installs ask, upgrades retain the saved provider, and a new non-interactive install defaults to Codex.

Non-interactive Agent installation requires `ATI_AGENT_CLOUD_ACCOUNT=you@example.com`; the Agent-only script also accepts `--cloud-account`. This is the ATI cloud account, separate from the Codex/Claude model login.

If PyPI downloads time out during a new Agent image build, set `ATI_AGENT_PIP_INDEX_URL` to a trusted HTTPS Python package index when running the installer. The default is `https://pypi.org/simple`. URLs containing credentials or query parameters are rejected. This setting only selects the build-time dependency source; existing images and running Agent account settings are preserved.

## Release selection and contributions

[Fixed deployment selection](docs/deployment-profile.md) · [Contributing](CONTRIBUTING.md) · [Security reports](SECURITY.md)

The default installer pins its source archive, the ten Trader images, local-tools and adapter source. Optional services and infrastructure have a separately stated scope. Existing 0.1.88 images do not acquire later main-branch fixes; installation and trading acceptance remain separate.
