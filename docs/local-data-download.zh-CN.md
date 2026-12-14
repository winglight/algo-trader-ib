# 本地 K 线下载
Studio 选择本地回测设备后，从该设备上 `ATI_MARKET_DATA_DIR` 中读取你自行下载的 Parquet 文件。缺少行情时，打开 ATI交易系统的 LTB 弹窗，进入「本地 K 线数据」查看说明。

安装器不下载行情。LTB 页面只读取本地覆盖并提供脚本/文档下载，不收密钥、不执行命令。

## 在已安装研究镜像中运行
在公共安装目录运行（Docker Compose v2）：
```sh
./scripts/download_market_data.sh --provider alpaca --symbols SPY,QQQ --timeframes 1m,5m --start 2025-01-01T00:00:00Z --end 2025-02-01T00:00:00Z
```
默认仅显示计划；你明确加 `--execute` 才下载。交互终端可省略 symbols/timeframes，由脚本提示输入列表。`--status` 只查看已有数据。三份 download_*.py 是同一共享 SDK CLI 的提供商启动器，需 ATI 已安装的 Python/SDK 环境，不是假称无依赖的独立程序。也可在已有授权 Python 环境安装 ati-shared-sdk[local-data] 后运行。

凭据仅在你本地环境配置，不写到网页、命令行参数、公开文件、截图或任务卡；公共 shell 只转发文档明确的提供商环境变量。权限错误不通过 sudo/chmod 全盘解决。

## 三种方式
* IB：历史行情使用已安装的 Broker Runner 和其当前启用的 IBKR 连接。可通过 `--ib-runner-url` 或 `ATI_IBKR_RESEARCH_RUNNER_URL` 指定内部 Runner 地址。启动脚本默认在安装生成的 Compose 网络中访问 `broker-runner-service:8115`。使用 `--ib-contracts /path/contracts.json` 按代码提供合约的 `conId` 和 `exchange`，并通过 `ATI_IB_CONTRACTS_FILE` 把这个文件只读挂载到容器。下载器调用 Runner 的合约查询和历史 K 线接口。支持 1m、5m、15m 和 1h，仍受 IBKR 历史行情权限及限速约束。
* Alpaca：本地配置 APCA_API_KEY_ID、APCA_API_SECRET_KEY；仅美股/ETF，raw 未调整，`--feed iex|sip` 按实际权限。支持1m/5m/15m/1h/1d。完整翻页；不把期货当股票，不自动购买订阅。
* Databento：本地 DATABENTO_API_KEY；明确 `--dataset` 与真实 raw instrument symbol。支持1m/1h/1d，不自动合成连续期货。`--execute --max-cost 5` 会先获得全部报价，再由终端确认或明确 `--confirm-cost`。max-cost 是报价上限而非账单绝对封顶，供应商按实际交付字节计费。拒绝/超额不下载，不自动重试收费下载。

## 文件与解释
容器默认 `/app/data/market-data`，宿主默认 `./data/market-data`（可设 ATI_MARKET_DATA_DIR）。研究运行只读；仅用户明确下载命令读写同一目录。文件为 bar_<timeframe>/<symbol>/YYYYMM_<symbol>_<timeframe>.parquet，原生UTC timestamp及OHLCV，按月原子替换、按时间戳去重，不删除旧分片。来源/合约/feed不同或旧文件来源未知时拒绝混入，请使用独立数据目录并明确选择研究数据源；辅助来源文件不是回测登记门槛。
开始时间含、结束时间不含，均须带时区。写入成功只表示实际行已保存，不代表连续/完整交易日；空数据报错，后续失败保留之前数据。界面显示真实时间戳范围和读取异常，不用文件名推整月完整。节省本地对应云计算 credits 不等于第三方 AI/数据/订阅免费。


Public installation: run `bash scripts/download_market_data.sh` after installing local offline tools. Set keys only in your local shell, never in the webpage. Optional `ATI_IB_CONTRACTS_FILE` names a local exact-contract JSON mounted read-only; Gateway remains user-managed.
