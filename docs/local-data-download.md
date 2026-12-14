# Local bar downloads

Studio local backtests read the Parquet files you download to `ATI_MARKET_DATA_DIR` on the selected device. If bars are missing, open LTB → Local Bar Data in ATI Trading System and follow the download instructions.

The installer does not download market data. The LTB page only reads local coverage and downloads these files; it never accepts keys or runs commands.

## Run in the installed research image
From your public installation directory (Docker Compose v2):
```sh
./scripts/download_market_data.sh --provider alpaca --symbols SPY,QQQ --timeframes 1m,5m --start 2025-01-01T00:00:00Z --end 2025-02-01T00:00:00Z
```
The default only prints a plan. Add `--execute` to request downloads yourself. Omitting symbol/timeframe lists in an interactive terminal prompts for them. `--status` reads observed local bounds without network access. The downloaded `download_ib.py`, `download_alpaca.py`, and `download_databento.py` are equivalent provider-specific Python launchers requiring the installed ATI SDK environment, not dependency-free programs. They can also run in an authorized existing Python environment with `ati-shared-sdk[local-data]` installed.

Keep credentials only in your local environment; never enter them on the webpage, command line, public file, screenshot or issue. The public shell launcher forwards only the documented provider variables to the one-off container. Do not use `sudo` or change data ownership to work around permission failures.

## Three providers
* IB: historical data uses the installed Broker Runner and its active IBKR connection. Use `--ib-runner-url` or `ATI_IBKR_RESEARCH_RUNNER_URL` to select an internal Runner address. The launcher uses `broker-runner-service:8115` on the installed Compose network by default. `--ib-contracts /path/contracts.json` maps each label to a qualified contract with `conId` and `exchange`. Set `ATI_IB_CONTRACTS_FILE` to mount that file read-only. The downloader calls the Runner’s qualification and historical bar routes. Supported intervals are 1m, 5m, 15m and 1h. IBKR historical-data permissions and pacing still apply.
* Alpaca: configure `APCA_API_KEY_ID` and `APCA_API_SECRET_KEY` locally. This path supports US stock/ETF symbols, raw adjustment, `--feed iex|sip` with your actual entitlement, intervals 1m,5m,15m,1h,1d. It does not reinterpret futures symbols as equities. Pagination is exhausted and repeated cursors fail. A paid subscription may be required; the script never upgrades it.
* Databento: configure `DATABENTO_API_KEY` locally, specify `--dataset` and exact raw instrument symbols, intervals 1m,1h,1d. No inferred continuous-futures stitching or implicit contract roll. `--execute --max-cost 5` obtains all quotes before downloading; confirm the quoted purchase in your terminal or explicitly use `--confirm-cost`. The ceiling checks the quote, not a guaranteed invoice cap: Databento bills actual delivered bytes. Declining/over-ceiling never calls timeseries download. No automatic paid retries.

## Native files, safety and interpretation
Default container directory: `/app/data/market-data`; public host directory: `./data/market-data` (or `ATI_MARKET_DATA_DIR`). Normal research mounts it read-only; only the explicit download command mounts it read-write. Files use `bar_<timeframe>/<symbol>/YYYYMM_<symbol>_<timeframe>.parquet`, native UTC timestamp + OHLCV schema, per-month atomic replacement and timestamp deduplication. Never merge different contracts/providers/feed identities. If prior files have unknown provenance or different source evidence, use a separate data directory and explicitly select it for research; existing data is not overwritten or deleted. The source sidecar is import evidence only, never a backtest registration prerequisite.

`start` is inclusive and `end` exclusive, both timezone-qualified. A successful write means observed rows were written, not a promise of continuous/session-complete coverage. Empty data fails; readable earlier chunks remain after a later error. The UI reports actual timestamp bounds and unreadable files rather than inferring whole months from filenames. Local compute avoids corresponding cloud-compute credits, not provider/AI/subscription charges.


Public installation: run `bash scripts/download_market_data.sh` after installing local offline tools. Set keys only in your local shell, never in the webpage. Optional `ATI_IB_CONTRACTS_FILE` names a local exact-contract JSON mounted read-only; Gateway remains user-managed.
