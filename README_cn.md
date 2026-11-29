# ATI交易系统 · 本地安装

[English Version](README.md)

ATI Local Runtime 是 ATI交易系统 的本地运行版。它把交易工作台、API、账户、订单、行情、风控、策略、仿真和策略规格服务打包为一套 Docker Compose 环境，适合在个人电脑或自有服务器上运行。

官方网站：[ati.broyustudio.com](https://ati.broyustudio.com)
会员与产品页入口：[ati.broyustudio.com](https://ati.broyustudio.com)
云端 Strategy Studio：[ati-studio.broyustudio.com](https://ati-studio.broyustudio.com)
本地交易系统 Demo：[ati-trading.broyustudio.com](https://ati-trading.broyustudio.com)

开源 Broker adapters：[winglight/algo-trader-broker-adapters](https://github.com/winglight/algo-trader-broker-adapters)

本地版用于运行和验证自己的交易环境；云端 Studio 用于托管式 workflow 设计、云端试用和后续订阅能力。

交易端通过 Docker 在本机运行。首次体验选择「交易端」与 Sim，使用本机账号即可登录。Studio 连接可选，符合条件的账户可获一次 **14 天 Studio 试用，包含 0 credits**。首发安装范围不含 watchdog 或 ATI Options。请使用包含本地独立使用改造的发行镜像。

![ATI Local Runtime](images/screenshot.png)

## 许可证

本安装器仓库中明确适用本许可的 ATI 自有代码采用 [ATI Source Available License 1.0](LICENSE)，另有[中文说明](LICENSE.zh-CN.md)。个人学习、修改、研究，以及使用本人资金和账户交易免费，包括本人交易所得利润。机构生产使用、为他人运行账户或服务、白标、商业嵌入和商业再分发需要另行书面授权。

这是附带商用限制的**源码开放（source-available）**许可，不是 OSI 批准的开源许可证。许可证允许遵守其条件的非商业分享。另行许可的组件（包括采用 Apache 许可的 broker adapters）及已授权历史版本继续遵循各自条款。用户独立创建的策略和数据仍归用户。

本仓库许可证不会自动覆盖安装器下载的镜像或其他组件；请查阅各组件随附的许可和版本范围。Studio 订阅、credits、付费模块与更新分别适用其条款。商业授权请联系[官方支持](https://ati.broyustudio.com/support)。

## 功能概览

- 本地交易工作台：浏览器访问 `http://127.0.0.1:5173`。
- Broker adapter 支持 `sim`、`ibkr_paper`、`alpaca_paper`、统一承载受控 OKX Demo Spot 与 USDT 永续的 `ccxt_crypto`，以及内置受控 `projectx_topstep`；`sim` 始终安装，可同时启用多个 profile。
- 核心服务完整运行：API、account、orders、market data、risk、audit、screeners、strategy spec。
- 数据持久化：`.env`、`middle/.env`、`data/`、`logs/` 都保留在本机；其中云端连接状态与本机安装身份保存在 Redis 持久卷，更新镜像、重建容器或清理日志都不会要求重新绑定。
- 默认关闭后端 docs/redoc/openapi，默认不暴露后端、Redis、MariaDB 到宿主机公网端口。

![PnL Calendar](images/pnl-calendar.png)

## 一键安装

复制下面这一行到终端执行：

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/winglight/algo-trader-ib/main/scripts/install.sh)"
```

源码构建请按 [Trader 源码说明](https://github.com/winglight/algo-trader/blob/main/README.zh-CN.md) 构建镜像，并从安装器检出目录执行 `./setup_and_run.sh --local-images local --components trading`。

### 按系统安装

#### Windows（使用 WSL）

安装脚本必须在 WSL 的 Linux 终端中运行，不能直接在 PowerShell 或 CMD 中运行。
如果尚未安装 WSL，请以管理员身份打开 PowerShell，执行：

```powershell
wsl --install
```

按提示重启 Windows，打开已安装的 Linux 发行版（默认通常为 Ubuntu）并完成首次初始化，
然后在该 WSL 终端中执行上面的一键安装命令。脚本会在 WSL 内检查依赖；如果 Docker
尚不可用，会按 Linux 方式自动安装并启动 Docker，期间可能要求输入 WSL 用户的
`sudo` 密码。安装目录默认为 WSL 用户主目录下的 `~/ati-local-runtime`。

#### macOS

建议先从 [Docker 官网](https://www.docker.com/products/docker-desktop/) 手动安装
Docker Desktop，启动应用并等待 Docker Engine 就绪，
再打开“终端”执行上面的一键安装命令。脚本会检查 `docker compose` 和 Docker Engine；
如果尚未安装 Docker，会尝试通过 Homebrew 安装 Docker Desktop，但手动安装更便于
完成首次启动、权限确认和系统设置。安装目录默认为 `~/ati-local-runtime`。

#### Linux

在 Linux 终端中直接执行上面的一键安装命令。脚本检测到 Docker 不可用时，会在受支持的
`apt-get`、`dnf` 或 `yum` 系统上自动安装 Docker Engine、Compose 插件并启动 Docker
服务；安装系统软件时需要 root 权限或 `sudo`。如果安装后提示 Docker 组权限尚未生效，
请执行 `newgrp docker` 或重新登录，再重新运行一键安装命令。安装目录默认为
`~/ati-local-runtime`。

在以上环境中，脚本都会下载当前稳定部署组合的固定安装归档、检查运行依赖、交互式生成或保留配置、
拉取所选服务与 adapter 所需镜像/插件，并通过 Docker Compose 创建本地服务。

安装脚本会自动生成 Redis、MariaDB、Web 登录和 IB Gateway VNC 密码，并写入权限为
`0600` 的 `.env` 或 `middle/.env`。已有配置中的非空密码会在重跑或升级时保留。

交互安装只需要选择启用的 adapter 和初始 adapter，并填写所选券商 adapter 的凭证：

- 如果启用 IBKR：IBKR Paper 用户名和密码
- 如果启用 Alpaca：Alpaca Paper API key、secret 和 `iex`/`sip` data feed
- 如果启用 OKX Demo Spot + USDT 永续：OKX Demo API key、secret 和 passphrase
- 如果启用 ProjectX/Topstep：选择本地 `dry_run` 或 provider `read_only`；只读模式还需要 HTTPS API base URL、username、API key 和准确的 account selector

安装完成后打开：

```text
http://127.0.0.1:5173
```

默认登录账号：

```text
ati-local-user
```

密码可在 `.env` 的 `ADMIN_PASSWORD` 中查看。

### 更新版本

在首次安装时使用的同一环境中再次运行一键安装命令，并追加
`installer --update`：Windows 用户仍需在 WSL 终端中运行，macOS 和 Linux 用户在各自
终端中运行。

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/winglight/algo-trader-ib/main/scripts/install.sh)" installer --update
```

两个更新确认都默认继续，直接按回车即可。更新器选择当前稳定部署组合，核验安装归档与发布锁，
从 GHCR 按固定 digest 拉取镜像，并按固定提交与校验值更新 adapter 插件。启动新版应用前，会把 MariaDB
完整逻辑备份以 `all-databases.sql.gz` 写入安装目录同级的
`ati-local-runtime-backups/update-<UTC时间>/`。

更新安装器文件时会保留 `.env`、`middle/.env`、`data`、`logs`、`strategies` 和
`middle/data`。更新期间本地应用会进入维护停机，Redis/MariaDB 保持运行以完成备份；
更新完成后服务自动恢复。备份失败会终止应用启动，此时应用可能已因文件替换而停机。
更新器在停服前检查安装目录和备份目录所在磁盘，默认至少保留 1024 MiB 可用空间；
可用 `ATI_UPDATE_MIN_FREE_MB` 配置此最低余量，它不代表数据库备份大小估计。
备份直接经过 gzip 压缩，完整性校验通过后才写入 `BACKUP_COMPLETE`。
历史备份全部保留；空间不足时请压缩或迁移旧备份。恢复时用
`gzip -dc all-databases.sql.gz` 解压 SQL，再导入 MariaDB。

安装过期权功能后，更新器在停止服务和替换文件前检查旧 schema 降级。目标 SQL
须保留期权表并声明 `ATI_OPTIONS_SCHEMA_VERSION: 1` 或更高版本；否则由已安装的
检查器在当前 Orders 容器中只读核对数据库。未完成轮次、委托、预占、原生或归属
期权持仓、交割持仓及未解决证据都会阻断降级。平仓后也须由 Risk 和 Options 当前
进程确认新开仓已暂停，并取得新鲜完整的 Account 对账证据。拒绝或无法读取时保留
现有服务和文件，不自动回滚或清仓；镜像与版本兼容仍按发布验收检查。

使用 `ATI_UPDATE_IMAGE_TAG=<镜像版本>` 固定更新目标，并用 `ATI_PUBLIC_ARCHIVE_URL` 选择对应安装器版本的 ZIP。用发行说明核对镜像 tag、digest 和 schema 兼容性。尝试回退前先保存当前数据和更新备份；需要导入备份时，先在独立 MariaDB 恢复并验证，再按对应版本说明处理原环境。

无人值守更新必须同时传入 `--non-interactive` 并设置 `ATI_ALLOW_UPDATE=1`。安装器也会
检测 `unzip`；缺失时使用系统可用的 `apt-get`、`dnf`、`yum` 或 `apk` 自动安装
（非 root 用户需要 `sudo`）。

## Broker profiles

`sim` 始终启用且不需要券商账号。官方 Broker Runner 镜像内置统一的受控 `ccxt_crypto` profile：同一 profile 同时承载 `BTC/USDT`、`ETH/USDT` Spot 上下文，以及 `BTC/USDT:USDT`、`ETH/USDT:USDT` USDT 线性永续上下文。公开安装器会配置两套相互隔离的 execution/market-data target 和运行状态；永续固定为单向持仓、逐仓、2 倍杠杆。该 profile 仍仅限 OKX Demo，不启用生产环境、转账、提现或隐式 provider fallback。

`projectx_topstep` 内置在官方 Broker Runner 镜像中，公开安装器只允许两种模式。`dry_run` 的订单、成交、仓位和账户状态全部保留在本地，并使用本地行情；`read_only` 登录已配置的 ProjectX/Topstep provider，只观察所选账户、仓位、订单、成交与 MNQ 行情，不提供 provider 订单变更。安装器始终写入 `LIVE=false`、`PROVIDER_API_ACTIVATION_ENABLED=false`、`LOCAL_PERSONAL_DEVICE_ATTESTED=false` 和 `REMOTE_EXECUTION=false`，并拒绝 `provider_api`。因此选择该 profile 不会授权、提交、撤销、修改或平仓 provider 订单。

选择 `ibkr_paper` 或 `alpaca_paper` 后，安装器会从固定来源下载、校验并安装对应插件到持久化的 `data/broker-plugins/`；不会修改官方镜像，也不会在用户机器上构建业务镜像。`ibkr_paper` 还会启动 `middle/docker-compose.yml` 中的 `ib-gateway` profile。

插件准备、激活、清理和共享网络标记使用当前用户权限，不调用 sudo。历史安装若
存在当前用户无法操作的管理员所有文件，安装器会说明失败操作并停止，由目录所有者
或管理员确认访问权限后再重试。IB Gateway 容器可能另需将设置目录所有者设为
`1000:1000`；该操作会先说明范围并请求确认，再由 sudo 进行本机管理员认证。
非交互运行需要此权限时会明确报错，不等待输入密码。
启动应用容器前还会预建 `data/connector/` 作为 Docker 嵌套挂载目标；connector
文件仍保存在 `ATI_ENVIRONMENT_DIR/trading`，只读挂载到 `/app/data/connector`。

`ibkr_paper`、`alpaca_paper` 与 `ccxt_crypto` 的公开源代码、能力边界和开发说明见
[Broker adapters 仓库](https://github.com/winglight/algo-trader-broker-adapters)。
ProjectX 是 [ATI Local Runtime 主源码仓库](https://github.com/winglight/algo-trader)中的内置受控 profile，不是需要从 adapter 仓库另行安装的独立 package。

安装时选择初始 Adapter profile。独立发行版通过安装器配置 profile，页面热切换和 IB Gateway 自动恢复需要单独的运维能力。

自动化安装会自动生成基础服务密码。券商 adapter 的 secret 必须通过权限为 `0600`
或 `0400` 的文件传入；基础服务密码文件参数仍可用于显式覆盖，例如：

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

无人值守安装 OKX Demo 时，选择 `ccxt_crypto` 并提供三份 credential 文件：

```bash
./setup_and_run.sh --non-interactive \
  --enabled-adapters sim,ccxt_crypto \
  --initial-adapter ccxt_crypto \
  --okx-api-key-file /secure/okx-key \
  --okx-secret-key-file /secure/okx-secret \
  --okx-passphrase-file /secure/okx-passphrase
```

明文 credential 命令行参数会被拒绝。可先加 `--dry-run` 验证候选配置；dry-run 不提交 env，也不启动容器。

ProjectX 本地 dry-run 不需要 provider credential：

```bash
./setup_and_run.sh --non-interactive \
  --enabled-adapters sim,projectx_topstep \
  --initial-adapter projectx_topstep \
  --projectx-mode dry_run \
  --dry-run
```

ProjectX provider 只读模式必须使用权限受控的 credential 文件。API base URL 不是 secret，
但必须使用 HTTPS：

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

请把示例 URL 替换为账号获准使用的 ProjectX API endpoint。此处命令末尾的 `--dry-run` 表示只验证安装器候选配置，与 Adapter 的本地 `dry_run` 执行模式不是同一概念。

## 管理命令

```bash
docker compose ps
docker compose logs --tail=100 backend
```

先暂停策略并核对订单和仓位，再使用 `docker compose restart backend` 重启单个服务。
IB Gateway Paper 的状态由安装目录下 `middle/` 中的 `ib` profile 管理。
切勿使用 `down -v` 做日常停机。默认 Web 端口为 `127.0.0.1:5173`。

中间件在 `middle/` 下单独管理：

```bash
cd middle
docker compose ps
docker compose logs -f redis
docker compose logs -f mariadb
docker compose --profile ib logs -f ib-gateway
```

Redis 使用固定命名的持久卷保存本地安装身份、云端授权和运行租约，并启用每秒同步的 AOF。
installer 更新时会沿用当前 Redis 容器实际挂载的卷；不要执行 `docker compose down -v`
或手工删除该卷，否则系统会按新安装生成新的指纹；仅在需要 Studio 交互时重新绑定。

## 安全边界

- 默认使用[固定部署组合](docs/deployment-profile.md)；开发与自定义覆盖需显式选择并会标记其范围。
- 前端仅发布到 `127.0.0.1:5173`；后端和数据库留在 Docker 网络。
- 默认不发布 Redis、MariaDB、后端 API 服务端口。
- 默认不启用云平台、云端 Studio、Agents、AI Model Ops 或 News 服务。
- public 安装器会安装 Screeners 容器，按本地管理员权限启用该功能，
  并在 `config/screeners_service.env` 中自动生成或保留非空的
  `SCREENERS_GATEWAY_SHARED_SECRET`。backend 和 Screeners 都从这一份服务配置读取开关和密钥。
- 业务容器通过 Docker Compose 管理，均不挂载宿主机 Docker socket。
- P1/P2 源码的本地能力不受 Studio 绑定、会员到期或断网限制；本地账户认证、权限和原生风控仍保留。
- `.env`、`middle/.env`、`data/`、`logs/` 不应提交到公开仓库。

## 目录说明

- `docker-compose.yml`：本地应用服务。
- `middle/docker-compose.yml`：Redis、MariaDB，以及可选 IBKR Paper Gateway。
- `.env.example`：应用配置模板。
- `config/*.env.example`：各服务配置模板。
- `algo_trader.sql`：本地数据库初始化 SQL。

## 免责声明

- 本项目仅用于软件开发、研究、教育和模拟交易，不构成投资建议、交易建议、要约、招揽、经纪服务或任何收益承诺。
- 交易和自动化系统存在重大风险，包括程序错误、配置错误、网络或数据中断、延迟、重复或遗漏订单、券商或第三方服务故障以及全部本金损失。Paper 交易结果不代表实盘表现。
- 您应在下单前独立核验策略、订单、账户、行情权限和风险控制，并自行判断本项目是否符合所在地法律法规、券商协议和市场规则。任何第三方名称或链接不表示其对本项目的认可或担保。
- 本项目及相关资料按“现状”和“可用状态”提供，不保证准确性、完整性、持续可用性或适用于特定目的。在适用法律允许的最大范围内，维护者和贡献者不对因使用或无法使用本项目产生的交易损失、利润损失、数据损失或其他直接、间接、附带或后果性损害负责。

## 用户协议

下载、安装、配置、访问或使用本项目，即表示您同意以下条款：

1. 您具有接受本协议的法定资格；如代表组织使用，您已获得该组织的有效授权。
2. 您仅可将本项目用于合法用途以及您有权访问的账户和数据。当前公开券商 adapters 仅限 Paper/模拟环境；不得将其用于实盘交易，也不得绕过订阅、授权、风险确认、安全控制或其他使用限制。
3. 您负责保护账户、API key、密码及本地环境安全，并对由您的配置、策略、订单和操作产生的结果承担全部责任。
4. 您须遵守适用法律法规以及 Interactive Brokers、Alpaca 和其他第三方服务各自的协议、费用、行情许可和使用政策；第三方服务的可用性和行为不受本项目控制。
5. 本仓库 ATI 自有代码的复制、修改和分发受 [ATI Source Available License 1.0](LICENSE) 约束；另行许可的组件保留各自条款。云端服务、会员功能、镜像或其他产品能力可能适用其页面另行公布的产品和订阅条款。
6. 如果您不同意上述条款，请勿下载、安装、访问或使用本项目，并停止运行已部署的服务。


### 安装组件模式
`--components research|trading|agent|all`，也支持逗号分隔的组合。首次默认交易加回测、不选 Agent；升级保留已有组件。
- **research**：SDK 原生离线 `LOCAL_USER` 回测工具，加上隔离的 Studio 原生研究 connector。不安装交易服务；connector 需要绑定 Cloud 环境，离线工具不需要。
- **trading**：现有交易服务和只领取交易授权的 TRADING connector，不领取研究任务。
- **agent**：独立安装 Codex 或 Claude Code Agent，自动准备依赖、识别环境目录、引导登录、连接 Studio 并启动独立 Agent 容器；需要 Docker，不依赖交易端或回测环境。
- **all**：两者都安装。由一个 RESEARCH connector 维护共享安装身份及原有交易授权；只有精确验证旧 TRADING connector 后才交接，不并行运行两个身份 writer。交接不改交易服务、账户设置或历史订单。

安装流程不下载行情、不索取数据源 API key。LTB 弹窗只显示本地行情覆盖和使用说明；用户在终端提供自己的 key，选择 symbol/timeframe 列表，运行 IB、Alpaca 或 Databento 脚本。无页面的纯回测环境使用相同脚本和 Markdown 说明。

[原生研究环境及升级安全说明](docs/local-research-runtime.md) · [离线回测](docs/local-user-replay.md) · [行情下载说明](docs/local-data-download.zh-CN.md)

原生研究镜像仅包含受审核的执行文件和必要依赖，不发行整个 Cloud 管理、支付、后台服务。安装成功不代表研究任务已成功：仍需实际环境绑定、能力、签名任务/数据完整性、执行 manifest 兼容检查。不能用下载的本地 Parquet 偷换 Studio 已冻结 Cloud 数据块。实际镜像发布、洁净安装和中英文录屏仍是独立验收项，不能把本次源码测试当作这些验收已完成。


## AI / MCP（P2 源码 / P2 source）

Use **AI / MCP** in the local console to configure your own provider, connect an Agent, review tool scopes and revoke clients. Start with read/research permissions; trading and broker configuration require separate consent. The stdio bridge uses scoped credential files, with no automatic administrator login. See [setup, permissions and recovery / 配置、权限及恢复](docs/local-ai-mcp.md). These features require a reviewed P2 image; no new version is published by this documentation change.

本地控制台顶部 **AI / MCP** 统一提供自有模型配置、Agent 连接、权限目录与授权撤销。研究不能越权交易，原生风控仍生效。绑定可选，符合条件的账户首次绑定有 14 天免费会员试用，不附赠 credits。


New installations complete local setup without opening Studio binding or starting a Cloud connector. The installer prints the optional **14-day free membership trial** invitation (eligible first link, no credits). Use `--studio-connect` to connect explicitly, or `--no-studio-connect` to retain existing connectors without changing them. By default, existing connector configuration preserves its original strict update path; a marker does not prove authorization or readiness.

新安装默认不打开 Studio 绑定、不启动云连接器，先完成本地使用，并提示符合条件的账户首次绑定可获 **14 天免费会员试用，不附赠 credits**。需要连接时显式加 `--studio-connect`；`--no-studio-connect` 保留已有连接器且不修改。已有连接配置默认沿用原有严格更新流程，配置文件存在不代表授权或运行就绪。

## 一键安装器中的可选本地 Agent

在同一个组件选择步骤中按需选择：**1 交易端、2 本地回测环境、3 本地 Agent（Codex / Claude Code）**。只装回测输入 `2`，只装 Agent 输入 `3`，回测加 Agent 输入 `2,3`，三项全装输入 `1,2,3`。回测与 Agent 均不依赖交易端；只装 Agent 需要 Docker。Agent 默认不选。

选中 Agent 后，再选择 Codex 或 Claude Code。升级保留上次选择，切换类型仍复用 ATI 设备绑定；只安装或调用所选 CLI。安装器在 Docker 镜像内准备 Python 与所选 Codex 或 Claude Code CLI、识别环境目录、复用已有登录与绑定，并启动独立 Agent 容器。只有首次模型登录或设备绑定需要用户按浏览器提示确认。收到成功心跳后才报告上线，随后在 Studio 的执行设置中分别选择 Agent 和回测设备。

生命周期统一由 Docker Compose 管理。宿主机不安装 Agent 虚拟环境、Codex/Claude CLI 或常驻代理，不注册 LaunchAgent 或 systemd 服务。

升级保留原有组件。`--components agent` 仅安装 Agent，也支持 `research,agent` 等组合；旧的 `all` 仍指交易加回测，三项全选使用 `all,agent`。`--no-studio-connect` 显式跳过绑定和启动。安装不创建研究或交易任务。

[完整安装说明](https://ati.broyustudio.com/local-runtime#local-environment-setup)。

自动化可通过 `--agent-provider codex` 或 `--agent-provider claude` 指定类型；未指定时交互安装会询问，升级保留已保存选择，首次非交互安装默认 Codex。

安装本地 Agent 时，先选择 Codex 或 Claude Code，再输入用于 Studio 的 ATI 云端账号邮箱（与模型账号不同）。安装器验证已有设备的账号归属，仅复用同账号绑定；local/public 版账号不同时使用独立 Agent 环境，保留原绑定。首次绑定在浏览器中登录所输入的账号并确认，其他账号无法批准；安装器不收集云账号密码。非交互安装必须显式提供 `ATI_AGENT_CLOUD_ACCOUNT=you@example.com`，Agent 单独安装脚本也支持 `--cloud-account`。

新建 Agent 镜像时若 PyPI 下载超时，可在运行安装器时设置 `ATI_AGENT_PIP_INDEX_URL`，指定可信的 HTTPS Python 包索引；默认仍为 `https://pypi.org/simple`。不接受含凭据或查询参数的地址。该配置只选择构建时的依赖来源，已有镜像和运行中的 Agent 账号配置保持不变。

## 发布组合与贡献

默认安装器固定安装源码归档、10 个 Trader 镜像、本地工具镜像与 Adapter 源码。详情见[固定部署组合与显式覆盖](docs/deployment-profile.md)；基础设施和可选服务有明确的范围限制。既有 0.1.88 镜像不包含后来合入 main 的修复，安装与交易验收仍单独进行。

[贡献指南](CONTRIBUTING.md) · [安全问题报告](SECURITY.md)
