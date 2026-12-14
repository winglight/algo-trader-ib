-- ATI_OPTIONS_SCHEMA_VERSION: 1
-- Schema initialization for local algo-trader runtime services.
--
-- This script provisions the MariaDB tables required by the local main
-- application and runtime services.

CREATE TABLE IF NOT EXISTS config (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    config_key VARCHAR(191) NOT NULL,
    config_value LONGTEXT NULL,
    description TEXT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT uq_config_config_key UNIQUE KEY (config_key)
);

-- Database-backed Broker Runner adapter catalog and account profiles.  Adapter
-- software installation is still owned by the reviewed installer/update flow;
-- these tables never carry package names, entrypoints, images, commands, or
-- host paths supplied by the web API.
CREATE TABLE IF NOT EXISTS broker_adapter_types (
    adapter_type VARCHAR(64) NOT NULL PRIMARY KEY,
    display_name VARCHAR(191) NOT NULL,
    installed_version VARCHAR(64) NOT NULL,
    protocol_version VARCHAR(64) NOT NULL,
    management_mode VARCHAR(32) NOT NULL,
    release_tier VARCHAR(32) NOT NULL,
    config_schema_version VARCHAR(64) NOT NULL,
    config_schema_json JSON NOT NULL,
    ui_schema_json JSON NOT NULL,
    capabilities_json JSON NOT NULL,
    available TINYINT(1) NOT NULL DEFAULT 0,
    installed_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    KEY idx_broker_adapter_types_available (available, release_tier)
);

CREATE TABLE IF NOT EXISTS broker_adapter_profiles (
    id CHAR(36) NOT NULL PRIMARY KEY,
    profile_id VARCHAR(64) NOT NULL,
    adapter_type VARCHAR(64) NOT NULL,
    display_name VARCHAR(191) NOT NULL,
    environment VARCHAR(32) NOT NULL,
    management_mode VARCHAR(32) NOT NULL,
    enabled TINYINT(1) NOT NULL DEFAULT 1,
    lifecycle_status VARCHAR(32) NOT NULL,
    configuration_status VARCHAR(32) NOT NULL,
    diagnostic_codes_json JSON NOT NULL,
    config_schema_version VARCHAR(64) NOT NULL,
    config_json JSON NOT NULL,
    config_fingerprint CHAR(64) NOT NULL,
    current_broker_account_id CHAR(36) NULL,
    revision BIGINT NOT NULL DEFAULT 1,
    created_by VARCHAR(191) NOT NULL,
    updated_by VARCHAR(191) NOT NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    deleted_at DATETIME(6) NULL,
    -- Written by the service on create/delete. MariaDB 11.4 rejects the old
    -- generated expression because it references adapter_type in this table.
    singleton_adapter_type VARCHAR(64) NULL,
    CONSTRAINT uq_broker_adapter_profiles_profile_id UNIQUE KEY (profile_id),
    CONSTRAINT uq_broker_adapter_profiles_singleton UNIQUE KEY (singleton_adapter_type),
    KEY idx_broker_adapter_profiles_type_status (adapter_type, lifecycle_status, enabled),
    CONSTRAINT fk_broker_adapter_profiles_type FOREIGN KEY (adapter_type)
        REFERENCES broker_adapter_types(adapter_type) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE IF NOT EXISTS broker_adapter_profile_credentials (
    profile_id CHAR(36) NOT NULL PRIMARY KEY,
    secrets_json JSON NOT NULL,
    updated_by VARCHAR(191) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    CONSTRAINT fk_broker_profile_credentials_profile FOREIGN KEY (profile_id)
        REFERENCES broker_adapter_profiles(id) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE IF NOT EXISTS broker_accounts (
    id CHAR(36) NOT NULL PRIMARY KEY,
    profile_id CHAR(36) NOT NULL,
    broker_account_ref VARCHAR(191) NULL,
    broker_account_ref_hash CHAR(64) NULL,
    broker_account_masked VARCHAR(64) NULL,
    display_name VARCHAR(191) NULL,
    base_currency VARCHAR(16) NULL,
    status VARCHAR(32) NOT NULL,
    last_snapshot_at DATETIME(6) NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    deleted_at DATETIME(6) NULL,
    CONSTRAINT uq_broker_accounts_profile_ref UNIQUE KEY (profile_id, broker_account_ref_hash),
    KEY idx_broker_accounts_profile_status (profile_id, status),
    CONSTRAINT fk_broker_accounts_profile FOREIGN KEY (profile_id)
        REFERENCES broker_adapter_profiles(id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE IF NOT EXISTS broker_account_fund_state (
    broker_account_id CHAR(36) NOT NULL PRIMARY KEY,
    equity DECIMAL(28,8) NOT NULL,
    cash_balance DECIMAL(28,8) NULL,
    buying_power DECIMAL(28,8) NULL,
    available_funds DECIMAL(28,8) NULL,
    maintenance_margin DECIMAL(28,8) NULL,
    initial_margin DECIMAL(28,8) NULL,
    unrealized_pnl DECIMAL(28,8) NULL,
    broker_daily_pnl DECIMAL(28,8) NULL,
    currency VARCHAR(16) NOT NULL,
    equity_source VARCHAR(32) NOT NULL,
    broker_observed_at DATETIME(6) NOT NULL,
    received_at DATETIME(6) NOT NULL,
    source_revision BIGINT NOT NULL,
    quality VARCHAR(32) NOT NULL,
    raw_schema_version VARCHAR(64) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    CONSTRAINT fk_broker_account_fund_state_account FOREIGN KEY (broker_account_id)
        REFERENCES broker_accounts(id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE IF NOT EXISTS broker_account_equity_snapshots (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    broker_account_id CHAR(36) NOT NULL,
    equity DECIMAL(28,8) NOT NULL,
    cash_balance DECIMAL(28,8) NULL,
    buying_power DECIMAL(28,8) NULL,
    available_funds DECIMAL(28,8) NULL,
    maintenance_margin DECIMAL(28,8) NULL,
    initial_margin DECIMAL(28,8) NULL,
    unrealized_pnl DECIMAL(28,8) NULL,
    broker_daily_pnl DECIMAL(28,8) NULL,
    net_cash_flow DECIMAL(28,8) NULL,
    currency VARCHAR(16) NOT NULL,
    equity_source VARCHAR(32) NOT NULL,
    broker_observed_at DATETIME(6) NOT NULL,
    received_at DATETIME(6) NOT NULL,
    source_revision BIGINT NOT NULL,
    quality VARCHAR(32) NOT NULL,
    raw_schema_version VARCHAR(64) NOT NULL,
    created_at DATETIME(6) NOT NULL,
    CONSTRAINT uq_broker_account_equity_revision UNIQUE KEY (broker_account_id, source_revision),
    KEY idx_broker_account_equity_observed (broker_account_id, broker_observed_at),
    CONSTRAINT fk_broker_account_equity_account FOREIGN KEY (broker_account_id)
        REFERENCES broker_accounts(id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE IF NOT EXISTS broker_account_equity_daily (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    broker_account_id CHAR(36) NOT NULL,
    trading_date_ny DATE NOT NULL,
    timezone VARCHAR(64) NOT NULL,
    opening_equity DECIMAL(28,8) NOT NULL,
    peak_equity DECIMAL(28,8) NOT NULL,
    low_equity DECIMAL(28,8) NOT NULL,
    latest_equity DECIMAL(28,8) NOT NULL,
    closing_equity DECIMAL(28,8) NULL,
    net_cash_flow DECIMAL(28,8) NULL,
    adjusted_equity_change DECIMAL(28,8) NULL,
    actual_daily_loss DECIMAL(28,8) NULL,
    broker_daily_pnl DECIMAL(28,8) NULL,
    currency VARCHAR(16) NOT NULL,
    equity_source VARCHAR(32) NOT NULL,
    metric_quality VARCHAR(32) NOT NULL,
    first_observed_at DATETIME(6) NOT NULL,
    last_observed_at DATETIME(6) NOT NULL,
    sample_count INT NOT NULL,
    source_revision BIGINT NOT NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    CONSTRAINT uq_broker_account_equity_daily UNIQUE KEY (broker_account_id, trading_date_ny),
    CONSTRAINT fk_broker_account_equity_daily_account FOREIGN KEY (broker_account_id)
        REFERENCES broker_accounts(id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE IF NOT EXISTS broker_profile_operations (
    operation_id CHAR(36) NOT NULL PRIMARY KEY,
    operation_type VARCHAR(32) NOT NULL,
    profile_id CHAR(36) NULL,
    status VARCHAR(32) NOT NULL,
    step VARCHAR(64) NOT NULL,
    idempotency_key VARCHAR(191) NOT NULL,
    actor VARCHAR(191) NOT NULL,
    correlation_id VARCHAR(191) NULL,
    previous_revision BIGINT NULL,
    target_revision BIGINT NULL,
    error_code VARCHAR(128) NULL,
    secret_free_error_message TEXT NULL,
    recovery_json JSON NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    completed_at DATETIME(6) NULL,
    CONSTRAINT uq_broker_profile_operations_idempotency UNIQUE KEY (idempotency_key),
    KEY idx_broker_profile_operations_profile (profile_id, created_at),
    CONSTRAINT fk_broker_profile_operations_profile FOREIGN KEY (profile_id)
        REFERENCES broker_adapter_profiles(id) ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE TABLE IF NOT EXISTS strategy_packages (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    package_key VARCHAR(191) NOT NULL,
    name VARCHAR(255) NOT NULL,
    description TEXT NULL,
    schema_version VARCHAR(32) NOT NULL DEFAULT 'spec.v2',
    package_type VARCHAR(64) NOT NULL DEFAULT 'STRATEGY_DEFINITION_PACKAGE',
    lifecycle_status VARCHAR(32) NOT NULL DEFAULT 'published',
    source_type VARCHAR(32) NOT NULL DEFAULT 'import',
    current_draft_version_id BIGINT UNSIGNED NULL,
    latest_published_version_id BIGINT UNSIGNED NULL,
    metadata_json LONGTEXT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT uq_strategy_packages_package_key UNIQUE KEY (package_key)
);

CREATE TABLE IF NOT EXISTS strategy_package_versions (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    package_id BIGINT UNSIGNED NOT NULL,
    version_no INT NOT NULL,
    version_label VARCHAR(64) NOT NULL,
    state VARCHAR(32) NOT NULL DEFAULT 'published',
    schema_version VARCHAR(32) NOT NULL DEFAULT 'spec.v2',
    package_manifest_json LONGTEXT NOT NULL,
    normalized_spec_json LONGTEXT NOT NULL,
    compiled_spec_json LONGTEXT NULL,
    compile_diagnostics_json LONGTEXT NULL,
    simulation_summary_json LONGTEXT NULL,
    compatibility_reports_json LONGTEXT NULL,
    release_metadata_json LONGTEXT NOT NULL,
    ui_layout_json LONGTEXT NULL,
    bundle_storage_mode VARCHAR(32) NOT NULL DEFAULT 'plaintext',
    bundle_encryption_policy_id VARCHAR(191) NULL,
    encrypted_bundle_json LONGTEXT NULL,
    encrypted_bundle_ref TEXT NULL,
    bundle_ciphertext_hash VARCHAR(128) NULL,
    bundle_plaintext_hash VARCHAR(128) NULL,
    spec_hash CHAR(64) NOT NULL,
    compiler_version VARCHAR(64) NULL,
    import_source VARCHAR(32) NOT NULL DEFAULT 'manual_upload',
    import_bundle_hash CHAR(64) NOT NULL,
    imported_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    imported_by VARCHAR(191) NULL,
    remote_package_key VARCHAR(191) NULL,
    remote_version_label VARCHAR(64) NULL,
    remote_published_at DATETIME NULL,
    update_channel VARCHAR(64) NULL,
    installed_from_release_uri TEXT NULL,
    import_diagnostics_json LONGTEXT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT uq_strategy_package_versions_package_version UNIQUE KEY (package_id, version_no),
    CONSTRAINT uq_strategy_package_versions_package_label UNIQUE KEY (package_id, version_label)
);


CREATE TABLE IF NOT EXISTS strategy_deployments (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    package_id BIGINT UNSIGNED NOT NULL,
    version_id BIGINT UNSIGNED NOT NULL,
    runtime_profile_key VARCHAR(128) NOT NULL,
    status VARCHAR(32) NOT NULL DEFAULT 'draft',
    symbol_override VARCHAR(64) NULL,
    runtime_override_json LONGTEXT NULL,
    compatibility_snapshot_json LONGTEXT NULL,
    deployment_validation_json LONGTEXT NULL,
    started_at DATETIME NULL,
    stopped_at DATETIME NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    run_id VARCHAR(64) NULL,
    runtime_state_json LONGTEXT NULL,
    subscription_bindings_json LONGTEXT NULL,
    last_heartbeat_at DATETIME NULL,
    deployment_version INT NOT NULL DEFAULT 1,
    KEY idx_strategy_deployments_status_updated (status, updated_at, id)
);

CREATE TABLE IF NOT EXISTS position_groups (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    group_key VARCHAR(64) NOT NULL,
    package_id BIGINT UNSIGNED NOT NULL,
    version_id BIGINT UNSIGNED NOT NULL,
    deployment_id BIGINT UNSIGNED NOT NULL,
    asset_family VARCHAR(32) NOT NULL DEFAULT 'NON_OPTION',
    underlying_symbol VARCHAR(64) NOT NULL,
    instrument_type VARCHAR(32) NOT NULL DEFAULT 'UNKNOWN',
    grouping_mode VARCHAR(32) NOT NULL DEFAULT 'STRATEGY_SYMBOL',
    status VARCHAR(32) NOT NULL DEFAULT 'open',
    entry_order_id BIGINT UNSIGNED NULL,
    exit_order_id BIGINT UNSIGNED NULL,
    net_quantity DECIMAL(24,8) NULL,
    avg_entry_price DECIMAL(24,8) NULL,
    avg_exit_price DECIMAL(24,8) NULL,
    realized_pnl DECIMAL(24,8) NULL,
    unrealized_pnl DECIMAL(24,8) NULL,
    metadata_json LONGTEXT NULL,
    opened_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    closed_at DATETIME NULL,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT uq_position_groups_group_key UNIQUE KEY (group_key),
    KEY idx_position_groups_deployment_updated (deployment_id, updated_at, id)
);

CREATE TABLE IF NOT EXISTS spec_runtime_events (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    package_id BIGINT UNSIGNED NULL,
    version_id BIGINT UNSIGNED NULL,
    deployment_id BIGINT UNSIGNED NULL,
    event_scope VARCHAR(64) NOT NULL,
    event_type VARCHAR(64) NOT NULL,
    event_name VARCHAR(128) NOT NULL,
    severity VARCHAR(16) NOT NULL DEFAULT 'info',
    payload_json LONGTEXT NULL,
    occurred_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    simulation_run_id BIGINT UNSIGNED NULL,
    run_id VARCHAR(64) NULL,
    trace_type VARCHAR(64) NULL,
    trace_id VARCHAR(191) NULL,
    node_id VARCHAR(128) NULL,
    order_id BIGINT UNSIGNED NULL,
    position_group_id BIGINT UNSIGNED NULL,
    correlation_id VARCHAR(191) NULL,
    INDEX idx_spec_runtime_events_occurred_id (occurred_at, id),
    KEY idx_spec_runtime_events_trace_event (trace_type, trace_id, event_name),
    KEY idx_spec_runtime_events_deployment_type_occurred (deployment_id, event_type, occurred_at, id)
);


CREATE TABLE IF NOT EXISTS orders (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    command_id VARCHAR(191) NULL,
    client_order_id VARCHAR(191) NULL,
    adapter_id VARCHAR(64) NOT NULL,
    adapter_order_id VARCHAR(191) NULL,
    adapter_order_ref VARCHAR(191) NULL,
    adapter_metadata JSON NOT NULL,
    symbol VARCHAR(64) NOT NULL,
    action VARCHAR(64) NULL,
    side VARCHAR(16) NULL,
    quantity DOUBLE NULL,
    order_type VARCHAR(32) NULL,
    price DOUBLE NULL,
    limit_price DOUBLE NULL,
    stop_price DOUBLE NULL,
    status VARCHAR(32) NOT NULL DEFAULT 'Submitted',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    executed_at DATETIME NULL,
    order_timestamp DATETIME NULL,
    fill_price DOUBLE NULL,
    filled_quantity DOUBLE NULL,
    remaining_quantity DOUBLE NULL,
    avg_fill_price DOUBLE NULL,
    order_source VARCHAR(32) NULL,
    strategy VARCHAR(191) NULL,
    strategy_name VARCHAR(191) NULL,
    metrics_owner_id VARCHAR(191) NULL,
    rule_id VARCHAR(191) NULL,
    position_effect VARCHAR(16) NULL,
    parent_order_id VARCHAR(191) NULL,
    exchange VARCHAR(64) NULL,
    sec_type VARCHAR(64) NULL,
    last_trade_date VARCHAR(32) NULL,
    strike DOUBLE NULL,
    option_right VARCHAR(8) NULL,
    underlying_symbol VARCHAR(64) NULL,
    primary_exchange VARCHAR(64) NULL,
    local_symbol VARCHAR(191) NULL,
    trading_class VARCHAR(64) NULL,
    contract_fingerprint VARCHAR(191) NULL,
    position_side VARCHAR(16) NULL,
    position_opened_at DATETIME NULL,
    entry_order_links LONGTEXT NULL,
    entry_strategy_ids LONGTEXT NULL,
    entry_strategy_names LONGTEXT NULL,
    notes TEXT NULL,
    commission DOUBLE NULL,
    pnl DOUBLE NULL,
    realized_pnl DOUBLE NULL,
    unrealized_pnl DOUBLE NULL,
    rejection_reason TEXT NULL,
    invoker VARCHAR(191) NULL,
    invoker_type VARCHAR(191) NULL,
    invoker_status VARCHAR(191) NULL,
    invoker_price DOUBLE NULL,
    account VARCHAR(191) NULL,
    source VARCHAR(191) NULL,
    raw_payload JSON NULL,
    pricing_trace_json LONGTEXT NULL,
    workflow_id VARCHAR(191) NULL,
    spec_hash VARCHAR(191) NULL,
    decision_trace_id VARCHAR(191) NULL,
    sim_run_id VARCHAR(191) NULL,
    exec_plan_id VARCHAR(191) NULL,
    package_id BIGINT UNSIGNED NULL,
    package_version_id BIGINT UNSIGNED NULL,
    deployment_id BIGINT UNSIGNED NULL,
    position_group_id BIGINT UNSIGNED NULL,
    order_spec_id VARCHAR(128) NULL,
    signal_node_id VARCHAR(128) NULL,
    ee_rule_id VARCHAR(128) NULL,
    intent_type VARCHAR(64) NULL,
    intent_id VARCHAR(128) NULL,
    correlation_id VARCHAR(191) NULL,
    pricing_policy VARCHAR(64) NULL,
    is_deleted TINYINT(1) NOT NULL DEFAULT 0,
    CONSTRAINT uq_orders_adapter_ref UNIQUE KEY (adapter_id, adapter_order_ref),
    CONSTRAINT uq_orders_adapter_order UNIQUE KEY (adapter_id, adapter_order_id),
    KEY idx_orders_adapter_created (adapter_id, created_at, id)
);


SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'orders'
      AND INDEX_NAME = 'idx_orders_symbol_status'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_orders_symbol_status ON orders (symbol, status)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'orders'
      AND INDEX_NAME = 'idx_orders_strategy'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_orders_strategy ON orders (strategy)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'orders'
      AND INDEX_NAME = 'idx_orders_metrics_owner'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_orders_metrics_owner ON orders (metrics_owner_id)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'orders'
      AND INDEX_NAME = 'idx_orders_created_at'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_orders_created_at ON orders (created_at)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'orders'
      AND INDEX_NAME = 'idx_orders_pnl_calendar_window'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_orders_pnl_calendar_window ON orders (is_deleted, created_at, parent_order_id)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'orders'
      AND INDEX_NAME = 'idx_orders_pnl_calendar_executed_window'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_orders_pnl_calendar_executed_window ON orders (is_deleted, executed_at, parent_order_id)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'orders'
      AND INDEX_NAME = 'idx_orders_pnl_calendar_updated_window'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_orders_pnl_calendar_updated_window ON orders (is_deleted, updated_at, parent_order_id)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'orders'
      AND INDEX_NAME = 'idx_orders_decision_trace_id'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_orders_decision_trace_id ON orders (decision_trace_id)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'orders'
      AND INDEX_NAME = 'idx_orders_sim_run_id'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_orders_sim_run_id ON orders (sim_run_id)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'orders'
      AND INDEX_NAME = 'idx_orders_exec_plan_id'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_orders_exec_plan_id ON orders (exec_plan_id)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

DELIMITER //
CREATE PROCEDURE backfill_orders_metrics_owner()
BEGIN
    DECLARE raw_payload_exists INT DEFAULT 0;
    DECLARE metrics_owner_exists INT DEFAULT 0;
    DECLARE decision_trace_exists INT DEFAULT 0;
    DECLARE sim_run_exists INT DEFAULT 0;
    DECLARE exec_plan_exists INT DEFAULT 0;

    SELECT COUNT(*) INTO raw_payload_exists
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'orders'
      AND COLUMN_NAME = 'raw_payload';

    SELECT COUNT(*) INTO metrics_owner_exists
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'orders'
      AND COLUMN_NAME = 'metrics_owner_id';

    SELECT COUNT(*) INTO decision_trace_exists
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'orders'
      AND COLUMN_NAME = 'decision_trace_id';

    SELECT COUNT(*) INTO sim_run_exists
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'orders'
      AND COLUMN_NAME = 'sim_run_id';

    SELECT COUNT(*) INTO exec_plan_exists
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'orders'
      AND COLUMN_NAME = 'exec_plan_id';

    IF raw_payload_exists > 0 AND metrics_owner_exists > 0 THEN
        UPDATE orders
        SET metrics_owner_id = NULLIF(
                RTRIM(LTRIM(REPLACE(JSON_EXTRACT(raw_payload, '$.metrics_owner_id'), '"', ''))),
                ''
            )
        WHERE metrics_owner_id IS NULL
          AND raw_payload IS NOT NULL
          AND JSON_EXTRACT(raw_payload, '$.metrics_owner_id') IS NOT NULL;

        UPDATE orders
        SET metrics_owner_id = NULLIF(
                RTRIM(LTRIM(REPLACE(JSON_EXTRACT(raw_payload, '$.metadata.metrics_owner_id'), '"', ''))),
                ''
            )
        WHERE metrics_owner_id IS NULL
          AND raw_payload IS NOT NULL
          AND JSON_EXTRACT(raw_payload, '$.metadata.metrics_owner_id') IS NOT NULL;
    END IF;

    IF raw_payload_exists > 0 AND decision_trace_exists > 0 THEN
        UPDATE orders
        SET decision_trace_id = NULLIF(
                RTRIM(LTRIM(REPLACE(JSON_EXTRACT(raw_payload, '$.decision_trace_id'), '"', ''))),
                ''
            )
        WHERE decision_trace_id IS NULL
          AND raw_payload IS NOT NULL
          AND JSON_EXTRACT(raw_payload, '$.decision_trace_id') IS NOT NULL;
    END IF;

    IF raw_payload_exists > 0 AND sim_run_exists > 0 THEN
        UPDATE orders
        SET sim_run_id = NULLIF(
                RTRIM(LTRIM(REPLACE(JSON_EXTRACT(raw_payload, '$.sim_run_id'), '"', ''))),
                ''
            )
        WHERE sim_run_id IS NULL
          AND raw_payload IS NOT NULL
          AND JSON_EXTRACT(raw_payload, '$.sim_run_id') IS NOT NULL;
    END IF;

    IF raw_payload_exists > 0 AND exec_plan_exists > 0 THEN
        UPDATE orders
        SET exec_plan_id = NULLIF(
                RTRIM(LTRIM(REPLACE(JSON_EXTRACT(raw_payload, '$.exec_plan_id'), '"', ''))),
                ''
            )
        WHERE exec_plan_id IS NULL
          AND raw_payload IS NOT NULL
          AND JSON_EXTRACT(raw_payload, '$.exec_plan_id') IS NOT NULL;
    END IF;
END//
DELIMITER ;
CALL backfill_orders_metrics_owner();
DROP PROCEDURE backfill_orders_metrics_owner;

CREATE TABLE IF NOT EXISTS order_fills (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    order_id BIGINT UNSIGNED NOT NULL,
    adapter_id VARCHAR(64) NOT NULL,
    adapter_execution_id VARCHAR(191) NOT NULL,
    adapter_metadata JSON NOT NULL,
    fill_time DATETIME NOT NULL,
    quantity DOUBLE NULL,
    price DOUBLE NULL,
    commission DOUBLE NULL,
    realized_pnl DOUBLE NULL,
    currency VARCHAR(16) NULL,
    commission_currency VARCHAR(16) NULL,
    pnl_currency VARCHAR(16) NULL,
    price_multiplier DOUBLE NULL,
    source_hash VARCHAR(64) NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_order_fills_adapter_exec (adapter_id, adapter_execution_id),
    KEY idx_order_fills_order_id (order_id),
    CONSTRAINT fk_order_fills_orders FOREIGN KEY (order_id)
        REFERENCES orders(id)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);

CREATE TABLE IF NOT EXISTS trade_logs (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NULL,
    account_id BIGINT UNSIGNED NULL,
    `date` DATE NOT NULL,
    `type` VARCHAR(16) NOT NULL,
    trades_count INT NULL,
    overall_feeling TEXT NULL,
    fact_record TEXT NULL,
    learning_points TEXT NULL,
    improvement_direction TEXT NULL,
    self_affirmation TEXT NULL,
    associated_trades JSON NULL,
    weekly_total_trades INT NULL,
    weekly_pnl_result DOUBLE NULL,
    weekly_max_win DOUBLE NULL,
    weekly_max_loss DOUBLE NULL,
    weekly_win_rate DOUBLE NULL,
    follows_daily_limit TINYINT(1) NULL,
    success_planned_trades JSON NULL,
    mistake_violated_plans JSON NULL,
    mistake_emotional_factors JSON NULL,
    next_good_habit TEXT NULL,
    next_mistake_to_avoid TEXT NULL,
    next_specific_actions TEXT NULL,
    weekly_affirmation TEXT NULL,
    system_strategy_improvement TEXT NULL,
    llm_log_id VARCHAR(64) NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'trade_logs'
      AND INDEX_NAME = 'idx_trade_logs_date_type'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_trade_logs_date_type ON trade_logs (`date`, `type`)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'trade_logs'
      AND INDEX_NAME = 'idx_trade_logs_user_id'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_trade_logs_user_id ON trade_logs (user_id)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'trade_logs'
      AND INDEX_NAME = 'idx_trade_logs_account_id'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_trade_logs_account_id ON trade_logs (account_id)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;


CREATE TABLE IF NOT EXISTS risk_rules (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    symbol VARCHAR(191) NULL,
    enabled TINYINT(1) NOT NULL DEFAULT 1,
    position_limit JSON NULL,
    loss_limit JSON NULL,
    stop_loss_offset DOUBLE NULL DEFAULT NULL,
    take_profit_offset DOUBLE NULL DEFAULT NULL,
    stop_loss_price DOUBLE NULL DEFAULT NULL,
    take_profit_price DOUBLE NULL DEFAULT NULL,
    max_loss_percent DOUBLE NULL DEFAULT NULL,
    max_time_span INT NULL DEFAULT NULL,
    trailing_stop JSON NULL DEFAULT NULL,
    auto_trailing TINYINT(1) NOT NULL DEFAULT 0,
    atr_params JSON NULL DEFAULT NULL,
    atr_day_percentage DOUBLE NULL DEFAULT NULL,
    session_decay DOUBLE NULL DEFAULT NULL,
    rule_type VARCHAR(64) NOT NULL DEFAULT 'fixed',
    min_adx DOUBLE NULL DEFAULT NULL,
    max_adx DOUBLE NULL DEFAULT NULL,
    min_atr_ratio DOUBLE NULL DEFAULT NULL,
    max_atr_ratio DOUBLE NULL DEFAULT NULL,
    max_bullish_fractals DOUBLE NULL DEFAULT NULL,
    max_bearish_fractals DOUBLE NULL DEFAULT NULL,
    notes TEXT NULL DEFAULT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'risk_rules'
      AND INDEX_NAME = 'idx_risk_rules_symbol_rule_type'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_risk_rules_symbol_rule_type ON risk_rules (symbol, rule_type)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'risk_rules'
      AND INDEX_NAME = 'idx_risk_rules_enabled'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_risk_rules_enabled ON risk_rules (enabled)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

CREATE TABLE IF NOT EXISTS notifications (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    message TEXT NOT NULL,
    level VARCHAR(32) NOT NULL DEFAULT 'info',
    category VARCHAR(64) NOT NULL DEFAULT 'general',
    title VARCHAR(191) NULL,
    metadata JSON NULL,
    is_read TINYINT(1) NOT NULL DEFAULT 0,
    read_at DATETIME NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'notifications'
      AND INDEX_NAME = 'idx_notifications_created_at'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_notifications_created_at ON notifications (created_at)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'notifications'
      AND INDEX_NAME = 'idx_notifications_is_read'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_notifications_is_read ON notifications (is_read)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

CREATE TABLE IF NOT EXISTS watchlist_groups (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(191) NOT NULL,
    group_type VARCHAR(32) NOT NULL DEFAULT 'manual',
    strategy_ref_id BIGINT UNSIGNED NULL,
    sort_order INT NOT NULL DEFAULT 0,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'watchlist_groups'
      AND INDEX_NAME = 'idx_watchlist_groups_sort'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_watchlist_groups_sort ON watchlist_groups (sort_order, id)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'watchlist_groups'
      AND INDEX_NAME = 'idx_watchlist_groups_type'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_watchlist_groups_type ON watchlist_groups (group_type)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

CREATE TABLE IF NOT EXISTS watchlist_items (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    group_ref_id BIGINT UNSIGNED NOT NULL,
    symbol VARCHAR(64) NOT NULL,
    sort_order INT NOT NULL DEFAULT 0,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT uq_watchlist_items_group_symbol UNIQUE KEY (group_ref_id, symbol),
    CONSTRAINT fk_watchlist_items_group FOREIGN KEY (group_ref_id)
        REFERENCES watchlist_groups (id)
        ON DELETE CASCADE
);

SET @idx_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'watchlist_items'
      AND INDEX_NAME = 'idx_watchlist_items_group_sort'
);
SET @sql = IF(@idx_exists = 0, 'CREATE INDEX idx_watchlist_items_group_sort ON watchlist_items (group_ref_id, sort_order, id)', 'DO 0');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

CREATE TABLE IF NOT EXISTS audit_events (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    event_id VARCHAR(64) NOT NULL,
    event_time DATETIME NOT NULL,
    event_name VARCHAR(191) NOT NULL,
    service VARCHAR(64) NOT NULL,
    stage VARCHAR(64) NOT NULL,
    level VARCHAR(16) NOT NULL DEFAULT 'info',
    correlation_id VARCHAR(128) NULL,
    strategy_id VARCHAR(128) NULL,
    symbols_json JSON NULL,
    client_id VARCHAR(128) NULL,
    session_id VARCHAR(128) NULL,
    params_json JSON NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT uq_audit_events_event_id UNIQUE KEY (event_id)
);

CREATE TABLE IF NOT EXISTS audit_rollups_daily (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    rollup_date DATE NOT NULL,
    service VARCHAR(64) NOT NULL,
    stage VARCHAR(64) NOT NULL,
    strategy_id VARCHAR(128) NULL,
    total_events INT NOT NULL DEFAULT 0,
    error_events INT NOT NULL DEFAULT 0,
    warn_events INT NOT NULL DEFAULT 0,
    conversion_rate DOUBLE NULL,
    metrics_json JSON NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS audit_issues (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    issue_key VARCHAR(191) NOT NULL,
    issue_type VARCHAR(64) NOT NULL,
    severity VARCHAR(16) NOT NULL DEFAULT 'warn',
    stage VARCHAR(64) NOT NULL,
    status VARCHAR(32) NOT NULL DEFAULT 'open',
    title VARCHAR(255) NOT NULL,
    description TEXT NULL,
    strategy_id VARCHAR(128) NULL,
    correlation_id VARCHAR(128) NULL,
    payload_json JSON NULL,
    detected_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    resolved_at DATETIME NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT uq_audit_issues_issue_key UNIQUE KEY (issue_key)
);

CREATE TABLE IF NOT EXISTS audit_config_changes (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    service VARCHAR(64) NOT NULL,
    config_key VARCHAR(191) NOT NULL,
    old_value_json JSON NULL,
    new_value_json JSON NULL,
    changed_by VARCHAR(128) NULL,
    changed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    correlation_id VARCHAR(128) NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS spec_runtime_backtest_baselines (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    baseline_id VARCHAR(191) NOT NULL,
    deployment_id BIGINT UNSIGNED NULL,
    package_id VARCHAR(191) NULL,
    version_id VARCHAR(191) NULL,
    workflow_id VARCHAR(191) NULL,
    backtest_run_id VARCHAR(191) NULL,
    source_id VARCHAR(191) NULL,
    baseline_json LONGTEXT NOT NULL,
    imported_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_spec_runtime_backtest_baselines_baseline_id UNIQUE KEY (baseline_id),
    KEY idx_spec_runtime_backtest_baselines_deployment_id (deployment_id),
    KEY idx_spec_runtime_backtest_baselines_package_id (package_id)
);

CREATE TABLE IF NOT EXISTS spec_runtime_daily_performance (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    performance_id VARCHAR(191) NOT NULL,
    deployment_id BIGINT UNSIGNED NOT NULL,
    package_id VARCHAR(191) NULL,
    version_id VARCHAR(191) NULL,
    trade_date DATE NOT NULL,
    realized_pnl DOUBLE NOT NULL DEFAULT 0,
    unrealized_pnl DOUBLE NOT NULL DEFAULT 0,
    total_pnl DOUBLE NOT NULL DEFAULT 0,
    trade_count INT NOT NULL DEFAULT 0,
    win_rate DOUBLE NULL,
    average_win DOUBLE NULL,
    average_loss DOUBLE NULL,
    expectancy DOUBLE NULL,
    profit_factor DOUBLE NULL,
    max_drawdown DOUBLE NULL,
    consecutive_losses INT NULL,
    average_slippage DOUBLE NULL,
    order_rejections INT NOT NULL DEFAULT 0,
    kill_switch_events INT NOT NULL DEFAULT 0,
    metrics_json LONGTEXT NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT uq_spec_runtime_daily_performance_id UNIQUE KEY (performance_id),
    CONSTRAINT uq_spec_runtime_daily_performance_deployment_date UNIQUE KEY (deployment_id, trade_date),
    KEY idx_spec_runtime_daily_performance_date (trade_date)
);

CREATE TABLE IF NOT EXISTS spec_runtime_performance_reports (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    report_id VARCHAR(191) NOT NULL,
    deployment_id BIGINT UNSIGNED NULL,
    package_id VARCHAR(191) NULL,
    version_id VARCHAR(191) NULL,
    period_type VARCHAR(32) NOT NULL,
    period_start DATETIME NOT NULL,
    period_end DATETIME NOT NULL,
    recommendation VARCHAR(64) NOT NULL,
    drift_type VARCHAR(64) NULL,
    llm_log_id VARCHAR(191) NULL,
    report_json LONGTEXT NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_spec_runtime_performance_reports_report_id UNIQUE KEY (report_id),
    KEY idx_spec_runtime_performance_reports_deployment_period (deployment_id, period_type, period_start),
    KEY idx_spec_runtime_performance_reports_package_period (package_id, period_type, period_start),
    KEY idx_spec_runtime_performance_reports_created_at (created_at)
);

CREATE TABLE IF NOT EXISTS spec_runtime_period_reports (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    report_id VARCHAR(191) NOT NULL,
    schema_version VARCHAR(64) NOT NULL,
    period_type VARCHAR(32) NOT NULL,
    period_start DATETIME NOT NULL,
    period_end DATETIME NOT NULL,
    timezone VARCHAR(64) NOT NULL,
    status VARCHAR(32) NOT NULL,
    data_status VARCHAR(32) NOT NULL,
    trade_count INT NOT NULL DEFAULT 0,
    strategy_count INT NOT NULL DEFAULT 0,
    net_pnl DOUBLE NOT NULL DEFAULT 0,
    final_recommendation VARCHAR(64) NULL,
    llm_status VARCHAR(64) NULL,
    llm_log_id VARCHAR(191) NULL,
    report_json LONGTEXT NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_spec_runtime_period_reports_report_id UNIQUE KEY (report_id),
    KEY idx_spec_runtime_period_reports_period (period_type, period_start, period_end),
    KEY idx_spec_runtime_period_reports_created_at (created_at),
    KEY idx_spec_runtime_period_reports_status (status, data_status)
);

CREATE TABLE IF NOT EXISTS spec_runtime_report_task_runs (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    run_id VARCHAR(191) NOT NULL,
    trigger_type VARCHAR(32) NOT NULL,
    status VARCHAR(32) NOT NULL,
    started_at DATETIME NOT NULL,
    completed_at DATETIME NULL,
    generated_count INT NOT NULL DEFAULT 0,
    skipped_count INT NOT NULL DEFAULT 0,
    error_count INT NOT NULL DEFAULT 0,
    llm_log_ids_json LONGTEXT NULL,
    details_json LONGTEXT NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_spec_runtime_report_task_runs_run_id UNIQUE KEY (run_id),
    KEY idx_spec_runtime_report_task_runs_started_at (started_at),
    KEY idx_spec_runtime_report_task_runs_status (status)
);

CREATE TABLE IF NOT EXISTS spec_runtime_report_schedule_executions (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    execution_key VARCHAR(191) NOT NULL,
    trigger_type VARCHAR(32) NOT NULL,
    period_type VARCHAR(32) NOT NULL,
    period_start DATETIME NOT NULL,
    period_end DATETIME NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_spec_runtime_report_schedule_executions_key UNIQUE KEY (execution_key),
    KEY idx_spec_runtime_report_schedule_executions_period (trigger_type, period_type, period_start, period_end)
);

CREATE TABLE IF NOT EXISTS spec_runtime_evaluation_settings (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    settings_key VARCHAR(191) NOT NULL DEFAULT 'default',
    settings_json LONGTEXT NOT NULL,
    updated_by VARCHAR(191) NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT uq_spec_runtime_evaluation_settings_key UNIQUE KEY (settings_key)
);

CREATE TABLE IF NOT EXISTS screeners_definitions (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    screener_id VARCHAR(191) NOT NULL,
    name VARCHAR(255) NOT NULL,
    adapter_binding_json JSON NOT NULL,
    enabled TINYINT(1) NOT NULL DEFAULT 1,
    active_revision_id BIGINT UNSIGNED NULL,
    status VARCHAR(64) NOT NULL DEFAULT 'DRAFT',
    created_by VARCHAR(191) NOT NULL,
    deleted_at DATETIME NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT uq_screeners_definitions_screener_id UNIQUE KEY (screener_id),
    KEY idx_screeners_definitions_status_updated (status, updated_at)
);

CREATE TABLE IF NOT EXISTS screeners_definition_revisions (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    definition_id BIGINT UNSIGNED NOT NULL,
    revision INT UNSIGNED NOT NULL,
    schema_version VARCHAR(64) NOT NULL,
    definition_json JSON NOT NULL,
    compiled_plan_json JSON NULL,
    definition_hash VARCHAR(128) NOT NULL,
    compiled_plan_hash VARCHAR(128) NULL,
    created_by VARCHAR(191) NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_screeners_definition_revision UNIQUE KEY (definition_id, revision),
    KEY idx_screeners_definition_revisions_hash (definition_hash),
    CONSTRAINT fk_screeners_definition_revisions_definition FOREIGN KEY (definition_id)
        REFERENCES screeners_definitions(id) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE IF NOT EXISTS screeners_adapter_capability_snapshots (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    capability_snapshot_id VARCHAR(191) NOT NULL,
    adapter_id VARCHAR(191) NOT NULL,
    provider VARCHAR(64) NOT NULL,
    profile_id VARCHAR(191) NULL,
    profile_json JSON NOT NULL,
    status VARCHAR(64) NOT NULL,
    probed_at DATETIME NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_screeners_capability_snapshot_id UNIQUE KEY (capability_snapshot_id),
    KEY idx_screeners_capability_adapter_probed (adapter_id, probed_at)
);

CREATE TABLE IF NOT EXISTS screeners_catalog_versions (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    provider VARCHAR(64) NOT NULL,
    version VARCHAR(191) NOT NULL,
    status VARCHAR(64) NOT NULL,
    source_hash VARCHAR(128) NOT NULL,
    fetched_at DATETIME NOT NULL,
    last_checked_at DATETIME NOT NULL,
    activated_at DATETIME NULL,
    error_json JSON NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_screeners_catalog_provider_version UNIQUE KEY (provider, version),
    KEY idx_screeners_catalog_provider_status (provider, status, activated_at)
);

CREATE TABLE IF NOT EXISTS screeners_catalog_items (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    version_id BIGINT UNSIGNED NOT NULL,
    kind VARCHAR(64) NOT NULL,
    item_key VARCHAR(255) NOT NULL,
    name VARCHAR(255) NOT NULL,
    description TEXT NULL,
    value_type VARCHAR(64) NULL,
    operators_json JSON NULL,
    enum_values_json JSON NULL,
    compatibility_json JSON NULL,
    search_text TEXT NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_screeners_catalog_item UNIQUE KEY (version_id, kind, item_key),
    KEY idx_screeners_catalog_items_lookup (version_id, kind, item_key),
    KEY idx_screeners_catalog_items_kind (version_id, kind),
    FULLTEXT KEY idx_screeners_catalog_items_search (search_text),
    CONSTRAINT fk_screeners_catalog_items_version FOREIGN KEY (version_id)
        REFERENCES screeners_catalog_versions(id) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE IF NOT EXISTS screeners_catalog_sync_runs (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    sync_run_id VARCHAR(191) NOT NULL,
    provider VARCHAR(64) NOT NULL,
    trigger_type VARCHAR(64) NOT NULL,
    status VARCHAR(64) NOT NULL,
    adapter_id VARCHAR(191) NULL,
    catalog_version VARCHAR(191) NULL,
    source_hash VARCHAR(128) NULL,
    counts_json JSON NULL,
    started_at DATETIME NOT NULL,
    finished_at DATETIME NULL,
    error_code VARCHAR(128) NULL,
    error_detail_json JSON NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_screeners_catalog_sync_run_id UNIQUE KEY (sync_run_id),
    KEY idx_screeners_catalog_sync_provider_started (provider, started_at),
    KEY idx_screeners_catalog_sync_status (status, started_at)
);

CREATE TABLE IF NOT EXISTS screeners_catalog_overrides (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    provider VARCHAR(64) NOT NULL,
    kind VARCHAR(64) NOT NULL,
    item_key VARCHAR(255) NOT NULL,
    name VARCHAR(255) NOT NULL,
    description TEXT NULL,
    compatibility_json JSON NULL,
    reason TEXT NOT NULL,
    enabled TINYINT(1) NOT NULL DEFAULT 1,
    unverified TINYINT(1) NOT NULL DEFAULT 1,
    created_by VARCHAR(191) NOT NULL,
    updated_by VARCHAR(191) NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT uq_screeners_catalog_override UNIQUE KEY (provider, kind, item_key),
    KEY idx_screeners_catalog_overrides_enabled (provider, kind, enabled)
);

CREATE TABLE IF NOT EXISTS screeners_runs (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    run_id VARCHAR(191) NOT NULL,
    definition_id BIGINT UNSIGNED NOT NULL,
    revision_id BIGINT UNSIGNED NOT NULL,
    mode VARCHAR(64) NOT NULL,
    session_date DATE NULL,
    status VARCHAR(64) NOT NULL,
    counts_json JSON NULL,
    started_at DATETIME NULL,
    finished_at DATETIME NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT uq_screeners_runs_run_id UNIQUE KEY (run_id),
    KEY idx_screeners_runs_definition_started (definition_id, started_at),
    KEY idx_screeners_runs_status (status, started_at),
    CONSTRAINT fk_screeners_runs_definition FOREIGN KEY (definition_id)
        REFERENCES screeners_definitions(id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_screeners_runs_revision FOREIGN KEY (revision_id)
        REFERENCES screeners_definition_revisions(id) ON DELETE RESTRICT ON UPDATE CASCADE
);

-- ATI_OPTIONS_V9_ORDERS_FILLS_BEGIN
CREATE TABLE IF NOT EXISTS option_fee_component_source (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    fill_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    source_kind VARCHAR(8) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    source_revision BIGINT UNSIGNED NOT NULL,
    payload JSON NOT NULL,
    payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    raw_ref VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    projection_revision BIGINT UNSIGNED NULL,
    projection_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    projection_payload JSON NULL,
    PRIMARY KEY (account_key,fill_id,source_kind,source_revision),
    KEY ix_fee_component_projection (account_key,fill_id,projection_revision),
    CHECK (source_kind IN ('BROKER','ACCOUNT')),
    CHECK (source_revision BETWEEN 1 AND 9007199254740991)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
-- Expand the existing fill authority; never recover option precision from DOUBLE.
ALTER TABLE order_fills
    ADD COLUMN IF NOT EXISTS quantity_decimal DECIMAL(65,12) NULL,
    ADD COLUMN IF NOT EXISTS price_decimal DECIMAL(65,12) NULL,
    ADD COLUMN IF NOT EXISTS commission_decimal DECIMAL(65,12) NULL,
    ADD COLUMN IF NOT EXISTS price_multiplier_decimal DECIMAL(65,12) NULL;

CREATE TABLE IF NOT EXISTS option_order_account (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    broker VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    environment VARCHAR(16) NOT NULL,
    account_id VARCHAR(128) NOT NULL,
    account_sequence BIGINT UNSIGNED NOT NULL DEFAULT 0,
    updated_at DATETIME(6) NOT NULL,
    CONSTRAINT ck_option_order_provider CHECK (broker REGEXP '^[A-Za-z0-9][A-Za-z0-9_.:-]{0,127}$'),
    CHECK (environment IN ('PAPER','LIVE'))
) ENGINE=InnoDB;
ALTER TABLE option_order_account
    DROP CONSTRAINT IF EXISTS CONSTRAINT_1,
    DROP CONSTRAINT IF EXISTS ck_option_order_provider,
    MODIFY COLUMN broker VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    ADD CONSTRAINT ck_option_order_provider CHECK (broker REGEXP '^[A-Za-z0-9][A-Za-z0-9_.:-]{0,127}$');

-- Immutable revisions reference the same existing financial fill, not a second fill ledger.
CREATE TABLE IF NOT EXISTS option_execution_identity (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    broker_execution_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    contract_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    revision BIGINT UNSIGNED NOT NULL,
    fill_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    order_fill_id BIGINT UNSIGNED NOT NULL,
    payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    payload JSON NOT NULL,
    raw_ref VARCHAR(128) NOT NULL,
    observed_at DATETIME(6) NOT NULL,
    PRIMARY KEY (account_key,broker_execution_id,contract_id,revision),
    UNIQUE KEY uq_option_execution_revision (order_fill_id,revision),
    UNIQUE KEY uq_option_domain_fill_revision (account_key,fill_id,revision),
    KEY idx_option_execution_fill (account_key,fill_id),
    CONSTRAINT fk_option_execution_fill FOREIGN KEY (order_fill_id) REFERENCES order_fills(id),
    CHECK (revision > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS option_fee_revision (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    fill_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    revision BIGINT UNSIGNED NOT NULL,
    order_fill_id BIGINT UNSIGNED NULL,
    fee_cash DECIMAL(65,12) NOT NULL,
    currency VARCHAR(3) NOT NULL,
    status VARCHAR(16) NOT NULL,
    payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    payload JSON NOT NULL,
    raw_ref VARCHAR(128) NOT NULL,
    observed_at DATETIME(6) NOT NULL,
    PRIMARY KEY (account_key,fill_id,revision),
    KEY idx_option_fee_fill (order_fill_id,revision),
    CONSTRAINT fk_option_fee_fill FOREIGN KEY (order_fill_id) REFERENCES order_fills(id),
    CHECK (revision > 0 AND currency='USD' AND status IN ('PROVISIONAL','FINAL'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS option_fill_outbox (
    event_id CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    account_sequence BIGINT UNSIGNED NOT NULL,
    event_kind VARCHAR(16) NOT NULL,
    payload JSON NOT NULL,
    created_at DATETIME(6) NOT NULL,
    published_at DATETIME(6) NULL,
    UNIQUE KEY uq_option_fill_account_sequence (account_key,account_sequence),
    CHECK (event_kind IN ('FILL_REVISION','FEE_REVISION'))
) ENGINE=InnoDB;
-- ATI_OPTIONS_V9_ORDERS_FILLS_END

-- ATI_OPTIONS_V9_WRITER_LEASES_BEGIN
-- Orders owns the exit writer fence. Expiry/renewal use database UTC time.
CREATE TABLE IF NOT EXISTS option_writer_lease (
    session_id VARCHAR(128) COLLATE utf8mb4_bin PRIMARY KEY,
    creation_token CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NULL,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    owner VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    epoch BIGINT UNSIGNED NOT NULL,
    profile_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    context_generation BIGINT UNSIGNED NOT NULL,
    expires_at DATETIME(6) NOT NULL,
    row_version BIGINT UNSIGNED NOT NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    KEY idx_option_writer_account (account_key),
    CONSTRAINT fk_option_writer_account FOREIGN KEY (account_key) REFERENCES option_order_account(account_key),
    CHECK (epoch BETWEEN 1 AND 9007199254740991),
    CHECK (context_generation BETWEEN 1 AND 9007199254740991),
    CHECK (row_version BETWEEN 1 AND 9007199254740991)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

ALTER TABLE option_writer_lease ADD COLUMN IF NOT EXISTS creation_token CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NULL;

CREATE TABLE IF NOT EXISTS option_writer_command (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    session_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    operation VARCHAR(8) NOT NULL,
    payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    response JSON NOT NULL,
    created_at DATETIME(6) NOT NULL,
    PRIMARY KEY (account_key,command_id),
    CONSTRAINT fk_option_writer_command FOREIGN KEY (session_id) REFERENCES option_writer_lease(session_id),
    CHECK (operation IN ('CLAIM','RENEW'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS option_writer_outbox (
    event_id CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    session_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    resource_version BIGINT UNSIGNED NOT NULL,
    event_kind VARCHAR(16) NOT NULL,
    payload JSON NOT NULL,
    created_at DATETIME(6) NOT NULL,
    published_at DATETIME(6) NULL,
    UNIQUE KEY uq_option_writer_version (session_id,resource_version),
    CONSTRAINT fk_option_writer_outbox FOREIGN KEY (session_id) REFERENCES option_writer_lease(session_id),
    CHECK (event_kind IN ('CLAIMED','RENEWED')),
    CHECK (resource_version BETWEEN 1 AND 9007199254740991)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS option_emergency_exit (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    session_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    active_session_id VARCHAR(128) COLLATE utf8mb4_bin NULL,
    phase VARCHAR(16) NOT NULL,
    resource_version BIGINT UNSIGNED NOT NULL,
    payload JSON NOT NULL,
    payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    PRIMARY KEY (account_key,command_id),
    UNIQUE KEY uq_emergency_active_session (active_session_id),
    KEY idx_emergency_session (account_key,session_id,created_at),
    CONSTRAINT fk_emergency_writer FOREIGN KEY (session_id) REFERENCES option_writer_lease(session_id),
    CHECK (phase IN ('ACTIVE','CLOSED')),
    CHECK ((phase='ACTIVE' AND active_session_id=session_id) OR (phase='CLOSED' AND active_session_id IS NULL)),
    CHECK (resource_version BETWEEN 1 AND 9007199254740991)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS option_emergency_event (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    resource_version BIGINT UNSIGNED NOT NULL,
    event_kind VARCHAR(16) NOT NULL,
    payload JSON NOT NULL,
    payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    created_at DATETIME(6) NOT NULL,
    PRIMARY KEY (account_key,command_id,resource_version),
    CONSTRAINT fk_emergency_event FOREIGN KEY (account_key,command_id) REFERENCES option_emergency_exit(account_key,command_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- ATI_OPTIONS_V9_WRITER_LEASES_END

-- ATI_OPTIONS_V9_ORDER_GROUPS_BEGIN
ALTER TABLE option_order_account
    ADD COLUMN IF NOT EXISTS ownership_sequence BIGINT UNSIGNED NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS ownership_reasons JSON NULL;

CREATE TABLE IF NOT EXISTS option_order_group (
    group_id VARCHAR(128) COLLATE utf8mb4_bin PRIMARY KEY,
    creation_token CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    intent_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    basket_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    round_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    session_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    plan_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    action VARCHAR(24) NOT NULL,
    status VARCHAR(24) NOT NULL DEFAULT 'PENDING',
    admission_phase VARCHAR(16) NOT NULL DEFAULT 'PENDING',
    resource_version BIGINT UNSIGNED NOT NULL DEFAULT 1,
    active_close_key VARCHAR(128) COLLATE utf8mb4_bin NULL,
    open_round_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    request JSON NOT NULL,
    frozen_spec JSON NOT NULL,
    close_permit JSON NULL,
    accepted_receipt JSON NOT NULL,
    expires_at DATETIME(6) NOT NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    UNIQUE KEY uq_option_group_command (account_key,command_id),
    UNIQUE KEY uq_option_active_close (active_close_key),
    UNIQUE KEY uq_option_initial_open_round (open_round_key),
    KEY idx_option_group_round (account_key,round_id),
    CONSTRAINT fk_option_group_account FOREIGN KEY (account_key) REFERENCES option_order_account(account_key),
    CONSTRAINT fk_option_group_writer FOREIGN KEY (session_id) REFERENCES option_writer_lease(session_id),
    CHECK (action IN ('OPEN','CLOSE','REDUCE_RESIDUAL')),
    CHECK (status IN ('PENDING','SENDING','SUBMISSION_UNKNOWN','ACKNOWLEDGED','PARTIALLY_FILLED','FILLED','CANCEL_PENDING','CANCELED','REJECTED','EXPIRED')),
    CHECK (admission_phase IN ('PENDING','AUTHORIZED','ABORTED')),
    CHECK (resource_version BETWEEN 1 AND 9007199254740991)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS option_order_leg (
    group_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    leg_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    order_id BIGINT UNSIGNED NOT NULL,
    contract_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    side VARCHAR(8) NOT NULL,
    ratio_qty BIGINT UNSIGNED NOT NULL,
    target_contracts DECIMAL(65,12) NOT NULL,
    filled_contracts DECIMAL(65,12) NOT NULL DEFAULT 0,
    binding JSON NOT NULL,
    PRIMARY KEY (group_id,leg_id),
    UNIQUE KEY uq_option_leg_order (order_id),
    CONSTRAINT fk_option_leg_group FOREIGN KEY (group_id) REFERENCES option_order_group(group_id),
    CONSTRAINT fk_option_leg_order FOREIGN KEY (order_id) REFERENCES orders(id),
    CHECK (side IN ('BUY','SELL') AND ratio_qty>0 AND target_contracts>0 AND filled_contracts>=0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS option_owned_lot (
    lot_id VARCHAR(128) COLLATE utf8mb4_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    group_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    leg_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    order_fill_id BIGINT UNSIGNED NOT NULL,
    fill_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    basket_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    round_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    contract_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    direction SMALLINT NOT NULL,
    open_contracts DECIMAL(65,12) NOT NULL,
    signed_open_contracts DECIMAL(65,12) NOT NULL,
    closed_contracts DECIMAL(65,12) NOT NULL DEFAULT 0,
    reserved_close_contracts DECIMAL(65,12) NOT NULL DEFAULT 0,
    signed_remaining_contracts DECIMAL(65,12) NOT NULL,
    source_ref VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    row_version BIGINT UNSIGNED NOT NULL DEFAULT 1,
    updated_at DATETIME(6) NOT NULL,
    UNIQUE KEY uq_option_lot_fill (order_fill_id),
    KEY idx_option_lot_account (account_key,basket_id,round_id),
    CONSTRAINT fk_option_lot_leg FOREIGN KEY (group_id,leg_id) REFERENCES option_order_leg(group_id,leg_id),
    CONSTRAINT fk_option_lot_fill FOREIGN KEY (order_fill_id) REFERENCES order_fills(id),
    CHECK (direction IN (-1,1) AND open_contracts>=0 AND closed_contracts>=0 AND reserved_close_contracts>=0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS option_close_allocation (
    group_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    lot_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    leg_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    contracts DECIMAL(65,12) NOT NULL,
    consumed_contracts DECIMAL(65,12) NOT NULL DEFAULT 0,
    released TINYINT(1) NOT NULL DEFAULT 0,
    PRIMARY KEY (group_id,lot_id),
    CONSTRAINT fk_option_allocation_leg FOREIGN KEY (group_id,leg_id) REFERENCES option_order_leg(group_id,leg_id),
    CONSTRAINT fk_option_allocation_lot FOREIGN KEY (lot_id) REFERENCES option_owned_lot(lot_id),
    CHECK (contracts>0 AND consumed_contracts>=0 AND released IN (0,1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS option_order_outbox (
    event_id CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    group_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    resource_version BIGINT UNSIGNED NOT NULL,
    event_kind VARCHAR(32) NOT NULL,
    payload JSON NOT NULL,
    created_at DATETIME(6) NOT NULL,
    published_at DATETIME(6) NULL,
    UNIQUE KEY uq_option_group_event (group_id,resource_version,event_kind),
    CONSTRAINT fk_option_order_outbox FOREIGN KEY (group_id) REFERENCES option_order_group(group_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS option_terminal_reconciliation (
    receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    session_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    payload JSON NOT NULL,
    created_at DATETIME(6) NOT NULL,
    KEY idx_option_terminal_session (account_key,session_id),
    CONSTRAINT fk_option_terminal_account FOREIGN KEY (account_key) REFERENCES option_order_account(account_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS option_cancel_command (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    group_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    request_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_payload JSON NOT NULL,
    accepted_receipt JSON NOT NULL,
    phase VARCHAR(16) NOT NULL,
    receipt_payload JSON NULL,
    receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    PRIMARY KEY (account_key,command_id),
    UNIQUE KEY uq_option_group_cancel (account_key,group_id),
    CONSTRAINT fk_option_cancel_group FOREIGN KEY (group_id) REFERENCES option_order_group(group_id),
    CHECK (phase IN ('PENDING','SENDING','ACKNOWLEDGED','UNKNOWN'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

ALTER TABLE option_close_allocation
    ADD COLUMN IF NOT EXISTS released_consumed_contracts DECIMAL(65,12) NULL;

CREATE TABLE IF NOT EXISTS option_close_reconciliation (
    receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    group_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    payload JSON NOT NULL,
    created_at DATETIME(6) NOT NULL,
    KEY idx_option_close_reconciliation (account_key,group_id),
    CONSTRAINT fk_option_close_reconciliation_group FOREIGN KEY (group_id) REFERENCES option_order_group(group_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS option_order_replacement (
    previous_group_id VARCHAR(128) COLLATE utf8mb4_bin PRIMARY KEY,
    next_group_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL UNIQUE,
    receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    created_at DATETIME(6) NOT NULL,
    CONSTRAINT fk_option_replacement_previous FOREIGN KEY (previous_group_id) REFERENCES option_order_group(group_id),
    CONSTRAINT fk_option_replacement_next FOREIGN KEY (next_group_id) REFERENCES option_order_group(group_id),
    CONSTRAINT fk_option_replacement_receipt FOREIGN KEY (receipt_hash) REFERENCES option_close_reconciliation(receipt_hash)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS option_reprice_request (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    group_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    request_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    request_payload JSON NOT NULL,
    accepted_receipt JSON NOT NULL,
    phase VARCHAR(16) NOT NULL,
    successor_group_id VARCHAR(128) COLLATE utf8mb4_bin NULL,
    created_at DATETIME(6) NOT NULL,
    PRIMARY KEY (account_key,command_id),
    UNIQUE KEY uq_option_reprice_group (account_key,group_id),
    CONSTRAINT fk_option_reprice_group FOREIGN KEY (group_id) REFERENCES option_order_group(group_id),
    CHECK (phase IN ('PENDING','REPLACED','SUPERSEDED'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


CREATE TABLE IF NOT EXISTS option_protection_recovery (
    recovery_id CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    session_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    terminal_receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    phase VARCHAR(16) NOT NULL,
    payload JSON NOT NULL,
    payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    created_at DATETIME(6) NOT NULL,
    resolved_at DATETIME(6) NULL,
    UNIQUE KEY uq_recovery_terminal (terminal_receipt_hash),
    KEY ix_pending_recovery (account_key,phase),
    CONSTRAINT fk_recovery_terminal FOREIGN KEY (terminal_receipt_hash) REFERENCES option_terminal_reconciliation(receipt_hash),
    CHECK (phase IN ('PENDING','ACTIVE','CLOSED'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

ALTER TABLE option_close_allocation
    ADD COLUMN IF NOT EXISTS reconciled_consumed_contracts DECIMAL(65,12) NULL,
    ADD COLUMN IF NOT EXISTS consumption_receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL;

CREATE TABLE IF NOT EXISTS option_allocation_reconciliation (
    receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    session_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    payload JSON NOT NULL,
    created_at DATETIME(6) NOT NULL,
    KEY idx_allocation_reconciliation_session (account_key,session_id,created_at),
    CONSTRAINT fk_allocation_reconciliation_writer FOREIGN KEY (session_id) REFERENCES option_writer_lease(session_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS option_lifecycle_allocation (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    request_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    activity_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    revision BIGINT UNSIGNED NOT NULL,
    financial_sequence BIGINT UNSIGNED NOT NULL,
    receipt JSON NOT NULL,
    receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    account_evidence JSON NOT NULL,
    evidence_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    created_at DATETIME(6) NOT NULL,
    PRIMARY KEY (account_key,command_id),
    UNIQUE KEY uq_lifecycle_allocation_sequence (account_key,financial_sequence),
    UNIQUE KEY uq_lifecycle_allocation_revision (account_key,activity_key,revision),
    CONSTRAINT fk_lifecycle_allocation_account FOREIGN KEY (account_key) REFERENCES option_order_account(account_key),
    CHECK (revision > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- ATI_OPTIONS_V9_ORDER_GROUPS_END
-- ATI_OPTIONS_V9_ORDER_INBOX_BEGIN
ALTER TABLE option_order_account
    ADD COLUMN IF NOT EXISTS raw_sequence BIGINT UNSIGNED NOT NULL DEFAULT 0;
ALTER TABLE option_order_group
    ADD COLUMN IF NOT EXISTS progress_reasons JSON NULL;

CREATE TABLE IF NOT EXISTS option_order_client_ref (
    group_id VARCHAR(128) COLLATE utf8mb4_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    client_order_ref VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    UNIQUE KEY uq_option_client_ref (account_key,client_order_ref),
    CONSTRAINT fk_option_client_group FOREIGN KEY (group_id) REFERENCES option_order_group(group_id),
    CONSTRAINT fk_option_client_account FOREIGN KEY (account_key) REFERENCES option_order_account(account_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS option_order_raw_inbox (
    receipt_id VARCHAR(128) COLLATE utf8mb4_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    receive_sequence BIGINT UNSIGNED NOT NULL,
    source VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    native_event_id VARCHAR(128) COLLATE utf8mb4_bin NULL,
    observed_target JSON NOT NULL,
    raw_payload LONGBLOB NOT NULL,
    raw_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    processing_state VARCHAR(16) NOT NULL DEFAULT 'RECEIVED',
    normalized JSON NULL,
    normalized_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    native_identity_evidence JSON NULL,
    native_identity_evidence_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    reason VARCHAR(64) NULL,
    result_ref JSON NULL,
    received_at DATETIME(6) NOT NULL,
    applied_at DATETIME(6) NULL,
    UNIQUE KEY uq_option_raw_sequence (account_key,receive_sequence),
    KEY idx_option_raw_pending (account_key,processing_state,receive_sequence),
    CONSTRAINT fk_option_raw_account FOREIGN KEY (account_key) REFERENCES option_order_account(account_key),
    CHECK (processing_state IN ('RECEIVED','PENDING','APPLIED','QUARANTINED')),
    CHECK (receive_sequence BETWEEN 1 AND 9007199254740991)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS option_broker_order_link (
    link_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    broker_order_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    broker_order_session_key VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    group_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    leg_id VARCHAR(128) COLLATE utf8mb4_bin NULL,
    client_order_ref VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    evidence_receipt_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    UNIQUE KEY uq_option_native_order (account_key,broker_order_session_key,broker_order_id),
    CONSTRAINT fk_option_link_group FOREIGN KEY (group_id) REFERENCES option_order_group(group_id),
    CONSTRAINT fk_option_link_leg FOREIGN KEY (group_id,leg_id) REFERENCES option_order_leg(group_id,leg_id),
    CONSTRAINT fk_option_link_evidence FOREIGN KEY (evidence_receipt_id) REFERENCES option_order_raw_inbox(receipt_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS option_order_effect_owner (
    execution_key VARCHAR(68) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    fill_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    group_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    leg_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    UNIQUE KEY uq_option_effect_owner (account_key,fill_id),
    CONSTRAINT fk_option_effect_leg FOREIGN KEY (group_id,leg_id) REFERENCES option_order_leg(group_id,leg_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS option_order_status_fact (
    receipt_id VARCHAR(128) COLLATE utf8mb4_bin PRIMARY KEY,
    group_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    status VARCHAR(24) NOT NULL,
    effective_at DATETIME(6) NOT NULL,
    CONSTRAINT fk_option_status_group FOREIGN KEY (group_id) REFERENCES option_order_group(group_id),
    CONSTRAINT fk_option_status_raw FOREIGN KEY (receipt_id) REFERENCES option_order_raw_inbox(receipt_id),
    CHECK (status IN ('ACKNOWLEDGED','PARTIALLY_FILLED','FILLED','CANCEL_PENDING','CANCELED','REJECTED','EXPIRED'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
ALTER TABLE option_order_raw_inbox
    ADD COLUMN IF NOT EXISTS native_identity_evidence JSON NULL,
    ADD COLUMN IF NOT EXISTS native_identity_evidence_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL;

CREATE TABLE IF NOT EXISTS option_external_close_execution (
    execution_key VARCHAR(68) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    lot_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    receipt_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL UNIQUE,
    financial_sequence BIGINT UNSIGNED NOT NULL,
    proof JSON NOT NULL,
    proof_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    created_at DATETIME(6) NOT NULL,
    UNIQUE KEY uq_external_close_sequence (account_key,financial_sequence),
    CONSTRAINT fk_external_close_lot FOREIGN KEY (lot_id) REFERENCES option_owned_lot(lot_id),
    CONSTRAINT fk_external_close_raw FOREIGN KEY (receipt_id) REFERENCES option_order_raw_inbox(receipt_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- ATI_OPTIONS_V9_ORDER_INBOX_END


-- ATI_OPTIONS_V9_RUNNER_CONTEXT_BEGIN
-- Stable identity is shared by profiles. Generation is durable across restarts.
CREATE TABLE IF NOT EXISTS option_broker_account_identity (
    account_id VARCHAR(128) NOT NULL PRIMARY KEY,
    broker VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    environment VARCHAR(8) NOT NULL,
    native_identity_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    generation BIGINT NOT NULL DEFAULT 0,
    active_connection_id CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    UNIQUE KEY uq_option_native_identity (broker,environment,native_identity_hash),
    UNIQUE KEY uq_option_active_connection (active_connection_id),
    CONSTRAINT ck_option_identity_generation CHECK (generation >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
ALTER TABLE option_broker_account_identity MODIFY COLUMN broker VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin NOT NULL;

CREATE TABLE IF NOT EXISTS option_broker_connection (
    connection_id CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
    account_id VARCHAR(128) NOT NULL,
    generation BIGINT NOT NULL,
    profile_id VARCHAR(128) NOT NULL,
    profile_account_id VARCHAR(128) NOT NULL,
    profile_revision BIGINT NOT NULL,
    runner_instance_id VARCHAR(128) NOT NULL,
    connected_at DATETIME(6) NOT NULL,
    created_at DATETIME(6) NOT NULL,
    UNIQUE KEY uq_option_connection_generation (account_id,generation),
    CONSTRAINT fk_option_connection_identity FOREIGN KEY (account_id) REFERENCES option_broker_account_identity(account_id),
    CONSTRAINT ck_option_connection_generation CHECK (generation > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE IF NOT EXISTS broker_account_admission_fence (
    account_id VARCHAR(128) NOT NULL PRIMARY KEY,
    broker VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    environment VARCHAR(8) NOT NULL,
    native_identity_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    profile_identity_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    enforcement_version INT NOT NULL,
    created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    UNIQUE KEY uq_admission_native_identity (broker,environment,native_identity_hash),
    UNIQUE KEY uq_admission_profile_identity (broker,environment,profile_identity_hash),
    CONSTRAINT fk_admission_fence_identity FOREIGN KEY (account_id) REFERENCES option_broker_account_identity(account_id),
    CONSTRAINT ck_admission_fence_version CHECK (enforcement_version = 1)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
ALTER TABLE broker_account_admission_fence MODIFY COLUMN broker VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin NOT NULL;
-- ATI_OPTIONS_V9_RUNNER_CONTEXT_END


-- ATI_OPTIONS_V9_ACCOUNT_BEGIN
-- A01: Account owns broker evidence; Orders remains the owner of financial lots.
CREATE TABLE IF NOT EXISTS option_account_cursor (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
    broker VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    environment VARCHAR(8) NOT NULL,
    account_id VARCHAR(128) NOT NULL,
    profile_id VARCHAR(128) NULL,
    generation BIGINT NOT NULL DEFAULT 0,
    account_sequence BIGINT NOT NULL DEFAULT 0,
    as_of DATETIME(6) NULL,
    checkpoint CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    UNIQUE KEY uq_option_account_identity (broker,environment,account_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
ALTER TABLE option_account_cursor MODIFY COLUMN broker VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin NOT NULL;

CREATE TABLE IF NOT EXISTS option_account_broker_observation (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    observation_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    broker_snapshot_id VARCHAR(128) NOT NULL,
    payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    payload JSON NOT NULL,
    created_at DATETIME(6) NOT NULL,
    PRIMARY KEY (account_key,observation_key),
    CONSTRAINT fk_option_broker_observation_cursor FOREIGN KEY (account_key) REFERENCES option_account_cursor(account_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE IF NOT EXISTS option_account_snapshot (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    snapshot_id VARCHAR(128) NOT NULL,
    account_sequence BIGINT NOT NULL,
    request_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    profile_id VARCHAR(128) NOT NULL,
    generation BIGINT NOT NULL,
    as_of DATETIME(6) NOT NULL,
    checkpoint CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    equity_cash DECIMAL(65,12) NOT NULL,
    cash_available DECIMAL(65,12) NOT NULL,
    option_buying_power DECIMAL(65,12) NULL,
    payload JSON NOT NULL,
    created_at DATETIME(6) NOT NULL,
    PRIMARY KEY (account_key,snapshot_id),
    UNIQUE KEY uq_option_account_sequence (account_key,account_sequence),
    UNIQUE KEY uq_option_account_checkpoint (account_key,checkpoint),
    CONSTRAINT fk_option_account_snapshot_cursor FOREIGN KEY (account_key) REFERENCES option_account_cursor(account_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE IF NOT EXISTS option_account_lifecycle (
    sequence BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    activity_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    revision BIGINT NOT NULL,
    payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    payload JSON NOT NULL,
    effective_at DATETIME(6) NULL,
    received_at DATETIME(6) NOT NULL,
    UNIQUE KEY uq_option_lifecycle_revision (account_key,activity_key,revision),
    KEY idx_option_lifecycle_account_sequence (account_key,sequence),
    CONSTRAINT fk_option_account_lifecycle_cursor FOREIGN KEY (account_key) REFERENCES option_account_cursor(account_key),
    CONSTRAINT ck_option_lifecycle_revision CHECK (revision > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

-- Native account fees remain unallocated until exact financial ownership exists.
-- Cash is already reflected in broker balances; this is a reporting ledger.
CREATE TABLE IF NOT EXISTS option_account_fee (
    sequence BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    fee_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    fee_cash DECIMAL(65,12) NOT NULL,
    currency CHAR(3) NOT NULL,
    payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    payload JSON NOT NULL,
    received_at DATETIME(6) NOT NULL,
    UNIQUE KEY uq_option_account_fee (account_key,fee_key),
    KEY idx_option_account_fee_sequence (account_key,sequence),
    CONSTRAINT fk_option_account_fee_cursor FOREIGN KEY (account_key) REFERENCES option_account_cursor(account_key),
    CONSTRAINT ck_option_account_fee_currency CHECK (currency='USD')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE IF NOT EXISTS option_account_outbox (
    sequence BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    event_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    checkpoint CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    payload JSON NOT NULL,
    created_at DATETIME(6) NOT NULL,
    delivered_at DATETIME(6) NULL,
    UNIQUE KEY uq_option_account_event (event_id),
    KEY idx_option_account_outbox_pending (delivered_at,sequence),
    KEY idx_option_account_outbox_account (account_key,sequence),
    CONSTRAINT fk_option_account_outbox_cursor FOREIGN KEY (account_key) REFERENCES option_account_cursor(account_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
-- Native NTAs can provide only a broker date, retained in payload.
ALTER TABLE option_account_lifecycle MODIFY COLUMN effective_at DATETIME(6) NULL;
-- ATI_OPTIONS_V9_ACCOUNT_END


-- ATI_OPTIONS_V9_EXPOSURE_BEGIN
-- R01: all coordinated account order writers share these Risk-owned tables.
CREATE TABLE IF NOT EXISTS account_exposure_budget (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
    broker VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    environment VARCHAR(8) NOT NULL,
    account_id VARCHAR(128) NOT NULL,
    profile_id VARCHAR(128) NULL,
    generation BIGINT NOT NULL DEFAULT 0,
    snapshot_id VARCHAR(128) NULL,
    snapshot_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    account_checkpoint VARCHAR(128) NULL,
    as_of DATETIME(6) NULL,
    free_bp_cash DECIMAL(65,12) NOT NULL DEFAULT 0,
    cash_available DECIMAL(65,12) NOT NULL DEFAULT 0,
    open_risk_cash DECIMAL(65,12) NOT NULL DEFAULT 0,
    max_open_risk_cash DECIMAL(65,12) NOT NULL DEFAULT 0,
    bp_limit_cash DECIMAL(65,12) NOT NULL DEFAULT 0,
    complete BOOLEAN NOT NULL DEFAULT FALSE,
    unresolved_orders INT NOT NULL DEFAULT 0,
    unallocated_positions INT NOT NULL DEFAULT 0,
    all_order_writers_admission_version INT NOT NULL DEFAULT 0,
    options_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    global_halt BOOLEAN NOT NULL DEFAULT FALSE,
    revision BIGINT NOT NULL DEFAULT 0,
    UNIQUE KEY uq_exposure_account_identity (broker,environment,account_id),
    CONSTRAINT ck_exposure_budget_nonnegative CHECK (
        free_bp_cash >= 0 AND cash_available >= 0 AND open_risk_cash >= 0
        AND max_open_risk_cash >= 0 AND bp_limit_cash >= 0
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
ALTER TABLE account_exposure_budget MODIFY COLUMN broker VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin NOT NULL;

CREATE TABLE IF NOT EXISTS account_exposure_limits (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
    max_open_risk_cash DECIMAL(65,12) NOT NULL,
    bp_limit_cash DECIMAL(65,12) NOT NULL,
    resource_version BIGINT NOT NULL,
    updated_by VARCHAR(128) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    CONSTRAINT ck_account_user_limits CHECK (max_open_risk_cash >= 0 AND bp_limit_cash >= 0 AND resource_version >= 1)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE IF NOT EXISTS account_exposure_claims (
    reservation_id VARCHAR(128) NOT NULL PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_id VARCHAR(128) NOT NULL,
    request_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    order_payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    owner_domain VARCHAR(16) NOT NULL,
    owner_id VARCHAR(128) NOT NULL,
    profile_id VARCHAR(128) NOT NULL,
    generation BIGINT NOT NULL,
    status VARCHAR(16) NOT NULL,
    held_bp_cash DECIMAL(65,12) NOT NULL,
    held_cash DECIMAL(65,12) NOT NULL,
    held_risk_cash DECIMAL(65,12) NOT NULL,
    remaining_bp_cash DECIMAL(65,12) NOT NULL,
    remaining_cash DECIMAL(65,12) NOT NULL,
    bound_order_group_id VARCHAR(128) NULL,
    bound_legacy_order_id VARCHAR(128) NULL,
    account_checkpoint VARCHAR(128) NOT NULL,
    release_evidence_ref VARCHAR(128) NULL,
    reflection_evidence_ref VARCHAR(128) NULL,
    created_at DATETIME(6) NOT NULL,
    expires_at DATETIME(6) NULL,
    resource_version BIGINT NOT NULL DEFAULT 1,
    UNIQUE KEY uq_exposure_command (account_key,command_id),
    UNIQUE KEY uq_exposure_group (account_key,bound_order_group_id),
    UNIQUE KEY uq_exposure_legacy_order (account_key,bound_legacy_order_id),
    KEY idx_exposure_active (account_key,status,expires_at),
    CONSTRAINT fk_exposure_budget FOREIGN KEY (account_key) REFERENCES account_exposure_budget(account_key),
    CONSTRAINT ck_exposure_claim_status CHECK (status IN ('HELD','COMMITTED','REFLECTED','RELEASED','EXPIRED')),
    CONSTRAINT ck_exposure_claim_domain CHECK (owner_domain IN ('LEGACY','OPTIONS','MANUAL')),
    CONSTRAINT ck_exposure_claim_nonnegative CHECK (
        held_bp_cash >= 0 AND held_cash >= 0 AND held_risk_cash >= 0
        AND remaining_bp_cash >= 0 AND remaining_bp_cash <= held_bp_cash
        AND remaining_cash >= 0 AND remaining_cash <= held_cash
    ),
    CONSTRAINT ck_exposure_single_order CHECK (bound_order_group_id IS NULL OR bound_legacy_order_id IS NULL),
    CONSTRAINT ck_exposure_held_unbound CHECK (
        status != 'HELD' OR (bound_order_group_id IS NULL AND bound_legacy_order_id IS NULL)
    ),
    CONSTRAINT ck_exposure_claimed_bound CHECK (
        status NOT IN ('COMMITTED','REFLECTED') OR
        (owner_domain='OPTIONS' AND bound_order_group_id IS NOT NULL AND bound_legacy_order_id IS NULL) OR
        (owner_domain IN ('LEGACY','MANUAL') AND bound_legacy_order_id IS NOT NULL AND bound_order_group_id IS NULL)
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

ALTER TABLE account_exposure_budget ADD COLUMN IF NOT EXISTS broker_snapshot_id VARCHAR(128) NULL;

ALTER TABLE account_exposure_claims ADD COLUMN IF NOT EXISTS reflection_evidence_ref VARCHAR(128) NULL;
ALTER TABLE account_exposure_claims
    ADD COLUMN IF NOT EXISTS source_claim JSON NULL,
    ADD COLUMN IF NOT EXISTS claim_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL;

-- RECONCILE remains readable for historical receipts. Its executable API is retired.
CREATE TABLE IF NOT EXISTS risk_exposure_command (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    operation VARCHAR(16) NOT NULL,
    request_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    receipt JSON NOT NULL,
    created_at DATETIME(6) NOT NULL,
    PRIMARY KEY (account_key,command_id),
    CONSTRAINT fk_exposure_command_account FOREIGN KEY (account_key) REFERENCES account_exposure_budget(account_key),
    CONSTRAINT ck_exposure_command_operation CHECK (operation IN ('RESERVE','CLAIM','RELEASE','ACTIVATE','REFLECT','ADJUST','LIMITS','RECONCILE'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;


ALTER TABLE risk_exposure_command
    DROP CONSTRAINT IF EXISTS CONSTRAINT_1,
    DROP CONSTRAINT IF EXISTS ck_exposure_command_operation,
    ADD CONSTRAINT ck_exposure_command_operation CHECK (operation IN ('RESERVE','CLAIM','RELEASE','ACTIVATE','REFLECT','ADJUST','LIMITS','RECONCILE'));

CREATE TABLE IF NOT EXISTS risk_exposure_outbox (
    sequence_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    event_id VARCHAR(128) NOT NULL,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    aggregate_id VARCHAR(128) NOT NULL,
    event_type VARCHAR(64) NOT NULL,
    payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    payload JSON NOT NULL,
    created_at DATETIME(6) NOT NULL,
    delivered_at DATETIME(6) NULL,
    attempts INT NOT NULL DEFAULT 0,
    UNIQUE KEY uq_exposure_outbox_event (event_id),
    KEY idx_exposure_outbox_pending (delivered_at,sequence_id),
    KEY idx_exposure_outbox_account (account_key,sequence_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
ALTER TABLE account_exposure_budget ADD COLUMN IF NOT EXISTS option_recovery_required BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE account_exposure_budget ADD COLUMN IF NOT EXISTS account_evidence JSON NULL;
ALTER TABLE account_exposure_budget ADD COLUMN IF NOT EXISTS account_evidence_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL;
ALTER TABLE account_exposure_budget ADD COLUMN IF NOT EXISTS admission_evidence JSON NULL;
ALTER TABLE account_exposure_budget ADD COLUMN IF NOT EXISTS admission_evidence_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL;
-- ATI_OPTIONS_V9_EXPOSURE_END

CREATE TABLE IF NOT EXISTS screeners_run_stages (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    run_id VARCHAR(191) NOT NULL,
    stage_key VARCHAR(191) NOT NULL,
    logical_order INT UNSIGNED NOT NULL,
    status VARCHAR(64) NOT NULL,
    input_count INT UNSIGNED NOT NULL DEFAULT 0,
    output_count INT UNSIGNED NOT NULL DEFAULT 0,
    input_json JSON NULL,
    output_json JSON NULL,
    error_json JSON NULL,
    duration_ms BIGINT UNSIGNED NULL,
    started_at DATETIME NULL,
    finished_at DATETIME NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_screeners_run_stage UNIQUE KEY (run_id, stage_key),
    KEY idx_screeners_run_stages_order (run_id, logical_order),
    CONSTRAINT fk_screeners_run_stages_run FOREIGN KEY (run_id)
        REFERENCES screeners_runs(run_id) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE IF NOT EXISTS screeners_stage_symbol_results (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    stage_id BIGINT UNSIGNED NOT NULL,
    symbol_key VARCHAR(255) NOT NULL,
    status VARCHAR(64) NOT NULL,
    input_json JSON NULL,
    output_json JSON NULL,
    reason_code VARCHAR(128) NULL,
    error_json JSON NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    KEY idx_screeners_stage_symbols_status (stage_id, status, symbol_key),
    CONSTRAINT fk_screeners_stage_symbols_stage FOREIGN KEY (stage_id)
        REFERENCES screeners_run_stages(id) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE IF NOT EXISTS screeners_candidates (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    definition_id BIGINT UNSIGNED NOT NULL,
    run_id VARCHAR(191) NOT NULL,
    symbol_key VARCHAR(255) NOT NULL,
    symbol_label VARCHAR(64) NOT NULL,
    lifecycle VARCHAR(64) NOT NULL,
    fields_json JSON NOT NULL,
    discovery_json JSON NOT NULL,
    last_seen_at DATETIME NOT NULL,
    expires_at DATETIME NULL,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT uq_screeners_candidate UNIQUE KEY (definition_id, symbol_key),
    KEY idx_screeners_candidates_lifecycle (definition_id, lifecycle, last_seen_at),
    CONSTRAINT fk_screeners_candidates_definition FOREIGN KEY (definition_id)
        REFERENCES screeners_definitions(id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_screeners_candidates_run FOREIGN KEY (run_id)
        REFERENCES screeners_runs(run_id) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE IF NOT EXISTS screeners_symbol_field_cache (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    adapter_id VARCHAR(191) NOT NULL,
    symbol_key VARCHAR(255) NOT NULL,
    symbol_label VARCHAR(64) NOT NULL,
    contract_json JSON NOT NULL,
    fields_json JSON NOT NULL,
    status VARCHAR(32) NOT NULL DEFAULT 'READY',
    error_json JSON NULL,
    fetched_at DATETIME NOT NULL,
    expires_at DATETIME NOT NULL,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uq_screeners_symbol_field_cache (adapter_id, symbol_key),
    KEY idx_screeners_symbol_field_cache_expiry (expires_at)
);

-- UI-only candidate metadata. This table is deliberately separate from both
-- Preview values and fields used for live Screener qualification.
CREATE TABLE IF NOT EXISTS screeners_symbol_display_cache (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    adapter_id VARCHAR(191) NOT NULL,
    symbol_key VARCHAR(255) NOT NULL,
    symbol_label VARCHAR(64) NOT NULL,
    fields_json JSON NOT NULL,
    fetched_at DATETIME NOT NULL,
    expires_at DATETIME NOT NULL,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uq_screeners_symbol_display_cache (adapter_id, symbol_key),
    KEY idx_screeners_symbol_display_cache_expiry (expires_at)
);

CREATE TABLE IF NOT EXISTS screeners_events (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    event_id VARCHAR(191) NOT NULL,
    definition_id BIGINT UNSIGNED NOT NULL,
    run_id VARCHAR(191) NOT NULL,
    symbol_key VARCHAR(255) NOT NULL,
    event_type VARCHAR(128) NOT NULL,
    payload_json JSON NOT NULL,
    occurred_at DATETIME NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_screeners_events_event_id UNIQUE KEY (event_id),
    KEY idx_screeners_events_definition_occurred (definition_id, occurred_at),
    CONSTRAINT fk_screeners_events_definition FOREIGN KEY (definition_id)
        REFERENCES screeners_definitions(id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_screeners_events_run FOREIGN KEY (run_id)
        REFERENCES screeners_runs(run_id) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE IF NOT EXISTS screeners_actions (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    action_id VARCHAR(191) NOT NULL,
    event_id VARCHAR(191) NOT NULL,
    action_type VARCHAR(128) NOT NULL,
    status VARCHAR(64) NOT NULL,
    idempotency_key VARCHAR(191) NOT NULL,
    target_json JSON NOT NULL,
    result_json JSON NULL,
    error_json JSON NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT uq_screeners_actions_action_id UNIQUE KEY (action_id),
    CONSTRAINT uq_screeners_actions_idempotency UNIQUE KEY (idempotency_key),
    KEY idx_screeners_actions_event (event_id, status),
    CONSTRAINT fk_screeners_actions_event FOREIGN KEY (event_id)
        REFERENCES screeners_events(event_id) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE IF NOT EXISTS screeners_runtime_state (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    definition_id BIGINT UNSIGNED NOT NULL,
    revision_id BIGINT UNSIGNED NOT NULL,
    session_date DATE NULL,
    state VARCHAR(64) NOT NULL,
    stream_handles_json JSON NOT NULL,
    summary_json JSON NOT NULL,
    heartbeat_at DATETIME NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT uq_screeners_runtime_definition UNIQUE KEY (definition_id),
    KEY idx_screeners_runtime_state_heartbeat (state, heartbeat_at),
    CONSTRAINT fk_screeners_runtime_definition FOREIGN KEY (definition_id)
        REFERENCES screeners_definitions(id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_screeners_runtime_revision FOREIGN KEY (revision_id)
        REFERENCES screeners_definition_revisions(id) ON DELETE RESTRICT ON UPDATE CASCADE
);

-- ATI_OPTIONS_V9_EXECUTION_ALIASES_BEGIN
CREATE TABLE IF NOT EXISTS option_execution_alias (
    alias_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    match_candidate VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    contract_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    proof_payload JSON NOT NULL,
    proof_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    financial_execution_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    financial_effective_at VARCHAR(32) NOT NULL,
    identity_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    UNIQUE KEY uq_option_execution_alias (account_key,match_candidate,contract_id),
    CONSTRAINT fk_option_alias_account FOREIGN KEY (account_key) REFERENCES option_order_account(account_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS option_execution_alias_source (
    alias_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    source VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    native_execution_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    evidence_receipt_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    observed_effective_at VARCHAR(32) NOT NULL,
    source_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    PRIMARY KEY (alias_key,source),
    CONSTRAINT fk_option_alias_source FOREIGN KEY (alias_key) REFERENCES option_execution_alias(alias_key),
    CONSTRAINT fk_option_alias_receipt FOREIGN KEY (evidence_receipt_id) REFERENCES option_order_raw_inbox(receipt_id),
    CONSTRAINT ck_option_alias_source_name CHECK (CHAR_LENGTH(source) BETWEEN 1 AND 128)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
ALTER TABLE option_execution_alias_source
    DROP CONSTRAINT IF EXISTS CONSTRAINT_1,
    DROP CONSTRAINT IF EXISTS ck_option_alias_source_name,
    ADD CONSTRAINT ck_option_alias_source_name CHECK (CHAR_LENGTH(source) BETWEEN 1 AND 128);
-- ATI_OPTIONS_V9_EXECUTION_ALIASES_END

-- ATI_OPTIONS_V9_RUNNER_JOURNAL_BEGIN
CREATE TABLE IF NOT EXISTS broker_option_journal_account (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    account_id VARCHAR(128) NOT NULL,
    broker VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    environment VARCHAR(8) NOT NULL,
    event_sequence BIGINT UNSIGNED NOT NULL DEFAULT 0,
    CHECK (event_sequence<=9007199254740991)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
ALTER TABLE broker_option_journal_account MODIFY COLUMN broker VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin NOT NULL;

CREATE TABLE IF NOT EXISTS broker_option_raw_event (
    receipt_id VARCHAR(128) COLLATE utf8mb4_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    source VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    native_event_id VARCHAR(128) COLLATE utf8mb4_bin NULL,
    observed_target JSON NOT NULL,
    raw_payload LONGBLOB NOT NULL,
    raw_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    normalized JSON NULL,
    normalized_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    correlation_state VARCHAR(16) NOT NULL DEFAULT 'RAW',
    received_at DATETIME(6) NOT NULL,
    CONSTRAINT fk_option_runner_raw_account FOREIGN KEY (account_key) REFERENCES broker_option_journal_account(account_key),
    CHECK (correlation_state IN ('RAW','NORMALIZED'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS broker_option_watermark (
    watermark_id CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    source VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    dataset VARCHAR(16) NOT NULL,
    source_ref VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    payload JSON NOT NULL,
    payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    captured_through_sequence BIGINT UNSIGNED NOT NULL,
    UNIQUE KEY uq_option_runner_watermark (account_key,source,dataset,source_ref),
    CONSTRAINT fk_option_runner_watermark_account FOREIGN KEY (account_key) REFERENCES broker_option_journal_account(account_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS broker_option_event_outbox (
    event_id CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    event_sequence BIGINT UNSIGNED NOT NULL,
    event_kind VARCHAR(16) NOT NULL,
    payload JSON NOT NULL,
    created_at DATETIME(6) NOT NULL,
    published_at DATETIME(6) NULL,
    UNIQUE KEY uq_option_runner_event_sequence (account_key,event_sequence),
    CONSTRAINT fk_option_runner_event_account FOREIGN KEY (account_key) REFERENCES broker_option_journal_account(account_key),
    CHECK (event_kind IN ('RAW','NORMALIZED','WATERMARK'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- ATI_OPTIONS_V9_RUNNER_JOURNAL_END

-- ATI_OPTIONS_V9_RUNNER_NORMALIZATION_BEGIN
CREATE TABLE IF NOT EXISTS broker_option_qualification (
    evidence_id CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    adapter_id VARCHAR(64) COLLATE utf8mb4_bin NOT NULL,
    native_contract_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    local_symbol VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    canonical_id VARCHAR(68) COLLATE utf8mb4_bin NOT NULL,
    payload JSON NOT NULL,
    payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    observed_target JSON NOT NULL,
    created_at DATETIME(6) NOT NULL DEFAULT UTC_TIMESTAMP(6),
    KEY ix_runner_qualification_native (account_key,adapter_id,native_contract_id,local_symbol),
    CONSTRAINT fk_runner_qualification_account FOREIGN KEY (account_key) REFERENCES broker_option_journal_account(account_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS broker_option_normalization_cursor (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    after_sequence BIGINT UNSIGNED NOT NULL DEFAULT 0,
    CHECK (after_sequence<=9007199254740991),
    CONSTRAINT fk_runner_normalization_account FOREIGN KEY (account_key) REFERENCES broker_option_journal_account(account_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS broker_option_normalization_attempt (
    receipt_id VARCHAR(128) COLLATE utf8mb4_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    source_sequence BIGINT UNSIGNED NOT NULL,
    reason VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    observed_at DATETIME(6) NOT NULL DEFAULT UTC_TIMESTAMP(6),
    KEY ix_runner_normalization_pending (account_key,source_sequence),
    CONSTRAINT fk_runner_normalization_raw FOREIGN KEY (receipt_id) REFERENCES broker_option_raw_event(receipt_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT IGNORE INTO broker_option_normalization_attempt (receipt_id,account_key,source_sequence,reason)
SELECT r.receipt_id,r.account_key,e.event_sequence,IF(r.normalized_hash IS NULL,'UNPROCESSED','NORMALIZED')
FROM broker_option_raw_event r JOIN broker_option_event_outbox e
ON e.account_key=r.account_key AND e.event_kind='RAW'
AND JSON_UNQUOTE(JSON_EXTRACT(e.payload,'$.raw.receipt_id'))=r.receipt_id;
CREATE TABLE IF NOT EXISTS broker_option_fee_revision (
  account_key CHAR(64) NOT NULL,
  execution_family VARCHAR(128) NOT NULL,
  observation_hash CHAR(64) NOT NULL,
  input_hash CHAR(64) NOT NULL,
  financial_revision BIGINT NOT NULL,
  native_revision BIGINT NOT NULL,
  source VARCHAR(32) NOT NULL,
  generated_local DATETIME NULL,
  payload LONGTEXT NOT NULL,
  payload_hash CHAR(64) NOT NULL,
  PRIMARY KEY (account_key,execution_family,observation_hash),
  KEY idx_broker_option_fee_latest (account_key,execution_family,financial_revision),
  CONSTRAINT chk_broker_option_fee_revision CHECK (financial_revision>0 AND native_revision>0)
) ENGINE=InnoDB;
-- ATI_OPTIONS_V9_RUNNER_NORMALIZATION_END

-- ATI_OPTIONS_V9_RUNNER_ACTIVITIES_BEGIN
CREATE TABLE IF NOT EXISTS broker_option_activity_scan (
    scan_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    scan_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    query_payload JSON NOT NULL,
    query_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    page_cursor VARCHAR(128) COLLATE utf8mb4_bin NULL,
    pages_indexed INT UNSIGNED NOT NULL DEFAULT 0,
    records_indexed INT UNSIGNED NOT NULL DEFAULT 0,
    pagination_exhausted BOOLEAN NOT NULL DEFAULT FALSE,
    reason VARCHAR(128) NOT NULL,
    created_at DATETIME(6) NOT NULL DEFAULT UTC_TIMESTAMP(6),
    UNIQUE KEY uq_runner_activity_scan (account_key,scan_id),
    CHECK (pages_indexed<=10000 AND records_indexed<=1000000),
    CHECK (NOT pagination_exhausted OR page_cursor IS NULL),
    CONSTRAINT fk_runner_activity_scan_account FOREIGN KEY (account_key) REFERENCES broker_option_journal_account(account_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS broker_option_activity_page (
    page_id VARCHAR(128) COLLATE utf8mb4_bin PRIMARY KEY,
    scan_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    page_number INT UNSIGNED NOT NULL,
    accepted_number INT UNSIGNED NULL,
    cursor_in VARCHAR(128) COLLATE utf8mb4_bin NULL,
    cursor_out VARCHAR(128) COLLATE utf8mb4_bin NULL,
    observed_target JSON NOT NULL,
    request_payload JSON NOT NULL,
    raw_payload LONGBLOB NOT NULL,
    raw_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    capture_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    index_payload JSON NULL,
    index_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    state VARCHAR(16) NOT NULL DEFAULT 'RAW',
    reason VARCHAR(128) NOT NULL DEFAULT 'ACTIVITY_INDEX_PENDING',
    received_at DATETIME(6) NOT NULL DEFAULT UTC_TIMESTAMP(6),
    UNIQUE KEY uq_runner_activity_accepted_page (scan_key,accepted_number),
    KEY ix_runner_activity_pending (scan_key,page_number,state),
    KEY ix_runner_activity_cursor (scan_key,cursor_out),
    CONSTRAINT fk_runner_activity_page_scan FOREIGN KEY (scan_key) REFERENCES broker_option_activity_scan(scan_key),
    CHECK (state IN ('RAW','INDEXED','INVALID','STALE')),
    CHECK (page_number>0 AND page_number<=10000),
    CHECK ((state='INDEXED' AND accepted_number=page_number AND index_hash IS NOT NULL AND index_payload IS NOT NULL)
        OR (state<>'INDEXED' AND accepted_number IS NULL AND index_hash IS NULL AND index_payload IS NULL)),
    CHECK (OCTET_LENGTH(raw_payload)>0 AND OCTET_LENGTH(raw_payload)<=8388608)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS broker_option_activity_item (
    page_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    ordinal INT UNSIGNED NOT NULL,
    activity_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    activity_type VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    byte_start INT UNSIGNED NOT NULL,
    byte_end INT UNSIGNED NOT NULL,
    raw_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    PRIMARY KEY (page_id,ordinal),
    KEY ix_runner_activity_native (account_key,activity_type,activity_id),
    CONSTRAINT fk_runner_activity_item_page FOREIGN KEY (page_id) REFERENCES broker_option_activity_page(page_id),
    CHECK (ordinal<100 AND byte_start<byte_end AND byte_end<=8388608)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- ATI_OPTIONS_V9_RUNNER_ACTIVITIES_END

-- ATI_OPTIONS_V9_ACTIVITY_INTERPRETATION_BEGIN
CREATE TABLE IF NOT EXISTS broker_option_activity_work (
    work_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    page_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    ordinal INT UNSIGNED NOT NULL,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    processing_state VARCHAR(16) NOT NULL DEFAULT 'PENDING',
    reason VARCHAR(128) NOT NULL DEFAULT 'ACTIVITY_ORDER_PENDING',
    receipt_id VARCHAR(128) COLLATE utf8mb4_bin NULL,
    UNIQUE KEY uq_runner_activity_work (page_id,ordinal),
    KEY ix_runner_activity_work (account_key,processing_state,work_id),
    CONSTRAINT fk_runner_activity_work_item FOREIGN KEY (page_id,ordinal) REFERENCES broker_option_activity_item(page_id,ordinal),
    CONSTRAINT fk_runner_activity_work_raw FOREIGN KEY (receipt_id) REFERENCES broker_option_raw_event(receipt_id),
    CHECK (processing_state IN ('PENDING','PUBLISHED','NON_OPTION'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS broker_option_activity_replay_cursor (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    after_work_id BIGINT UNSIGNED NOT NULL DEFAULT 0,
    CONSTRAINT fk_runner_activity_replay_account FOREIGN KEY (account_key) REFERENCES broker_option_journal_account(account_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS broker_option_native_order_evidence (
    evidence_id VARCHAR(128) COLLATE utf8mb4_bin PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    requested_order_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    observed_target JSON NOT NULL,
    raw_payload LONGBLOB NOT NULL,
    raw_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    evidence_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    validated BOOLEAN NOT NULL DEFAULT FALSE,
    created_at DATETIME(6) NOT NULL DEFAULT UTC_TIMESTAMP(6),
    KEY ix_runner_native_order (account_key,requested_order_id,validated),
    CONSTRAINT fk_runner_native_order_account FOREIGN KEY (account_key) REFERENCES broker_option_journal_account(account_key),
    CHECK (OCTET_LENGTH(raw_payload)>0 AND OCTET_LENGTH(raw_payload)<=8388608)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT IGNORE INTO broker_option_activity_work (page_id,ordinal,account_key)
SELECT page_id,ordinal,account_key FROM broker_option_activity_item WHERE activity_type='FILL';
-- ATI_OPTIONS_V9_ACTIVITY_INTERPRETATION_END

-- ATI_OPTIONS_V9_ORDERS_CONSUMER_BEGIN
CREATE TABLE IF NOT EXISTS option_broker_feed_cursor (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    consumed_sequence BIGINT UNSIGNED NOT NULL DEFAULT 0,
    replay_sequence BIGINT UNSIGNED NOT NULL DEFAULT 0,
    CONSTRAINT fk_option_feed_cursor_account FOREIGN KEY (account_key) REFERENCES option_order_account(account_key),
    CHECK (consumed_sequence<=9007199254740991)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS option_broker_feed_event (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    source_sequence BIGINT UNSIGNED NOT NULL,
    event_id CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    event_kind VARCHAR(16) NOT NULL,
    runner_receipt_id VARCHAR(128) COLLATE utf8mb4_bin NULL,
    local_receipt_id VARCHAR(128) COLLATE utf8mb4_bin NULL,
    payload JSON NOT NULL,
    PRIMARY KEY (account_key,source_sequence),
    UNIQUE KEY uq_option_feed_event_id (account_key,event_id),
    KEY idx_option_feed_raw (account_key,runner_receipt_id,event_kind),
    CONSTRAINT fk_option_feed_event_account FOREIGN KEY (account_key) REFERENCES option_order_account(account_key),
    CONSTRAINT fk_option_feed_event_raw FOREIGN KEY (local_receipt_id) REFERENCES option_order_raw_inbox(receipt_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS option_account_fee_cursor (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    consumed_sequence BIGINT UNSIGNED NOT NULL DEFAULT 0,
    replay_sequence BIGINT UNSIGNED NOT NULL DEFAULT 0,
    CONSTRAINT fk_option_orders_fee_cursor FOREIGN KEY (account_key) REFERENCES option_order_account(account_key),
    CHECK (consumed_sequence<=9007199254740991 AND replay_sequence<=9007199254740991)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS option_account_fee_receipt (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    fee_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    source_cursor BIGINT UNSIGNED NOT NULL,
    fee_payload JSON NOT NULL,
    fee_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    account_page JSON NOT NULL,
    page_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    state VARCHAR(16) NOT NULL DEFAULT 'PENDING',
    reason VARCHAR(128) NULL,
    fill_id VARCHAR(128) COLLATE utf8mb4_bin NULL,
    fee_revision BIGINT UNSIGNED NULL,
    allocation_payload JSON NULL,
    allocation_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    received_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    attributed_at DATETIME(6) NULL,
    PRIMARY KEY (account_key,fee_key),
    UNIQUE KEY uq_option_account_fee_cursor (account_key,source_cursor),
    UNIQUE KEY uq_option_account_fee_revision (account_key,fill_id,fee_revision),
    KEY idx_option_account_fee_pending (account_key,state,source_cursor),
    CONSTRAINT fk_option_orders_fee_receipt FOREIGN KEY (account_key) REFERENCES option_order_account(account_key),
    CHECK (source_cursor BETWEEN 1 AND 9007199254740991),
    CHECK ((state='PENDING' AND fill_id IS NULL AND fee_revision IS NULL AND allocation_payload IS NULL AND allocation_hash IS NULL AND attributed_at IS NULL)
        OR (state='APPLIED' AND fill_id IS NOT NULL AND fee_revision IS NOT NULL AND allocation_payload IS NOT NULL AND allocation_hash IS NOT NULL AND attributed_at IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS option_account_fee_review (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    request_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    receipt JSON NOT NULL,
    receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    PRIMARY KEY (account_key,command_id),
    KEY idx_option_fee_review_command (command_id),
    CONSTRAINT fk_option_fee_review_account FOREIGN KEY (account_key) REFERENCES option_order_account(account_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- Serialize fee-review business commands independently of historical ledger keys.
-- Existing immutable receipts remain unchanged and are checked on first replay.
CREATE TABLE IF NOT EXISTS option_fee_review_command (
    command_id VARCHAR(128) COLLATE utf8mb4_bin PRIMARY KEY,
    request_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

ALTER TABLE option_account_fee_review ADD INDEX IF NOT EXISTS idx_option_fee_review_command (command_id);
-- ATI_OPTIONS_V9_ORDERS_CONSUMER_END


-- ATI_OPTIONS_V9_LEGACY_ADMISSION_BEGIN
CREATE TABLE IF NOT EXISTS order_exposure_dispatch (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    order_id BIGINT UNSIGNED NOT NULL,
    command_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    request_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    request_payload JSON NOT NULL,
    order_payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    reservation_id VARCHAR(128) COLLATE utf8mb4_bin NULL,
    receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    reservation_receipt JSON NULL,
    phase VARCHAR(16) NOT NULL,
    version BIGINT UNSIGNED NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    PRIMARY KEY (account_key,order_id),
    UNIQUE KEY uq_order_exposure_order (order_id),
    UNIQUE KEY uq_order_exposure_command (account_key,command_id),
    UNIQUE KEY uq_order_exposure_reservation (account_key,reservation_id),
    CONSTRAINT fk_order_exposure_account FOREIGN KEY (account_key) REFERENCES option_order_account(account_key),
    CONSTRAINT fk_order_exposure_order FOREIGN KEY (order_id) REFERENCES orders(id),
    CHECK (phase IN ('PREPARED','RESERVED','SENDING','ACKNOWLEDGED','UNKNOWN')),
    CHECK (version>=1),
    CHECK ((phase='PREPARED' AND reservation_id IS NULL AND receipt_hash IS NULL AND reservation_receipt IS NULL)
        OR (phase<>'PREPARED' AND reservation_id IS NOT NULL AND receipt_hash IS NOT NULL AND reservation_receipt IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
CREATE TABLE IF NOT EXISTS order_exposure_amendment (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    order_id BIGINT UNSIGNED NOT NULL,
    command_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    phase VARCHAR(16) NOT NULL,
    request_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    payload LONGTEXT NOT NULL,
    receipt LONGTEXT NULL,
    receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    PRIMARY KEY (account_key,command_id),
    KEY ix_exposure_amendment_order (order_id,phase),
    FOREIGN KEY (account_key,order_id) REFERENCES order_exposure_dispatch(account_key,order_id)
);
-- ATI_OPTIONS_V9_LEGACY_ADMISSION_END

-- ATI_OPTIONS_V9_CASH_ESTIMATION_BEGIN
ALTER TABLE order_exposure_dispatch
    ADD COLUMN IF NOT EXISTS estimation_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    ADD COLUMN IF NOT EXISTS estimation_evidence JSON NULL;
-- ATI_OPTIONS_V9_CASH_ESTIMATION_END

-- ATI_OPTIONS_V9_NATIVE_DISPATCH_BEGIN
ALTER TABLE order_exposure_dispatch
    ADD COLUMN IF NOT EXISTS native_dispatch_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    ADD COLUMN IF NOT EXISTS native_dispatch_payload JSON NULL;

CREATE TABLE IF NOT EXISTS broker_stock_dispatch (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    account_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    order_id BIGINT UNSIGNED NOT NULL,
    command_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    reservation_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    client_order_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    request_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    request_payload JSON NOT NULL,
    authorization_payload JSON NOT NULL,
    authorization_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    phase VARCHAR(16) NOT NULL,
    receipt_payload JSON NULL,
    receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    PRIMARY KEY (account_key,order_id),
    UNIQUE KEY uq_broker_dispatch_command (account_key,command_id),
    UNIQUE KEY uq_broker_dispatch_reservation (account_key,reservation_id),
    UNIQUE KEY uq_broker_dispatch_client (account_key,client_order_id),
    CHECK (phase IN ('SENDING','ACKNOWLEDGED','UNKNOWN')),
    CHECK ((phase='ACKNOWLEDGED' AND receipt_payload IS NOT NULL AND receipt_hash IS NOT NULL)
        OR (phase<>'ACKNOWLEDGED' AND receipt_payload IS NULL AND receipt_hash IS NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE IF NOT EXISTS broker_cash_cancel (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    account_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    order_id BIGINT UNSIGNED NOT NULL,
    request_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    request_payload JSON NOT NULL,
    authority_payload JSON NOT NULL,
    authority_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    native_payload MEDIUMBLOB NULL,
    native_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    phase VARCHAR(16) NOT NULL,
    created_at DATETIME(6) NOT NULL,
    PRIMARY KEY (account_key,order_id),
    CONSTRAINT fk_cash_cancel_account FOREIGN KEY (account_id) REFERENCES option_broker_account_identity(account_id),
    CHECK (phase IN ('SENDING','REQUESTED','UNKNOWN')),
    CHECK ((native_payload IS NULL AND native_hash IS NULL) OR (native_payload IS NOT NULL AND native_hash IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE IF NOT EXISTS broker_cash_order_evidence (
    evidence_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    account_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    order_id BIGINT UNSIGNED NOT NULL,
    raw_payload MEDIUMBLOB NOT NULL,
    raw_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    payload JSON NOT NULL,
    created_at DATETIME(6) NOT NULL,
    KEY idx_cash_evidence_order (account_key,order_id),
    CONSTRAINT fk_cash_evidence_account FOREIGN KEY (account_id) REFERENCES option_broker_account_identity(account_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE IF NOT EXISTS order_cash_control (
    request_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    order_id BIGINT UNSIGNED NOT NULL,
    request_payload JSON NOT NULL,
    created_at DATETIME(6) NOT NULL,
    KEY idx_cash_control_order (account_key,order_id),
    CONSTRAINT fk_cash_control_order FOREIGN KEY (account_key,order_id) REFERENCES order_exposure_dispatch(account_key,order_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE IF NOT EXISTS order_cash_terminal (
    evidence_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    order_id BIGINT UNSIGNED NOT NULL,
    evidence_payload JSON NOT NULL,
    created_at DATETIME(6) NOT NULL,
    KEY idx_cash_terminal_order (account_key,order_id),
    CONSTRAINT fk_cash_terminal_order FOREIGN KEY (account_key,order_id) REFERENCES order_exposure_dispatch(account_key,order_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
ALTER TABLE order_exposure_dispatch
    ADD COLUMN IF NOT EXISTS terminal_evidence_ref CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    ADD COLUMN IF NOT EXISTS settlement_receipt JSON NULL,
    ADD COLUMN IF NOT EXISTS settlement_receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL;
CREATE TABLE IF NOT EXISTS order_cash_reflection (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    order_id BIGINT UNSIGNED NOT NULL,
    evidence_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    evidence_payload JSON NOT NULL,
    payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    receipt JSON NULL,
    receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    completed_at DATETIME(6) NULL,
    PRIMARY KEY (account_key,order_id),
    UNIQUE KEY uq_cash_reflection_evidence (evidence_hash),
    CONSTRAINT fk_cash_reflection_order FOREIGN KEY (order_id) REFERENCES orders(id),
    CHECK ((receipt IS NULL AND receipt_hash IS NULL AND completed_at IS NULL)
        OR (receipt IS NOT NULL AND receipt_hash IS NOT NULL AND completed_at IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS order_delivery_close (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    request_ref CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    lot_id CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    request_payload JSON NOT NULL,
    order_id BIGINT UNSIGNED NULL,
    allocation_payload JSON NULL,
    reduction_ref CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    phase VARCHAR(16) NOT NULL,
    reserved_quantity BIGINT UNSIGNED NOT NULL DEFAULT 0,
    consumed_quantity BIGINT UNSIGNED NOT NULL DEFAULT 0,
    terminal_ref CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (account_key,command_id),
    UNIQUE KEY uq_delivery_close_request (request_ref),
    UNIQUE KEY uq_delivery_close_order (order_id),
    UNIQUE KEY uq_delivery_close_reduction (reduction_ref),
    KEY idx_delivery_close_lot (account_key,lot_id),
    CONSTRAINT fk_delivery_close_order FOREIGN KEY (order_id) REFERENCES orders(id),
    CHECK (phase IN ('PENDING','RESERVED','SETTLED')),
    CHECK ((phase='PENDING' AND order_id IS NULL AND allocation_payload IS NULL AND reduction_ref IS NULL
            AND terminal_ref IS NULL AND reserved_quantity=0 AND consumed_quantity=0)
        OR (phase='RESERVED' AND order_id IS NOT NULL AND allocation_payload IS NOT NULL AND reduction_ref IS NOT NULL
            AND terminal_ref IS NULL AND reserved_quantity>0 AND consumed_quantity=0)
        OR (phase='SETTLED' AND order_id IS NOT NULL AND allocation_payload IS NOT NULL AND reduction_ref IS NOT NULL
            AND terminal_ref IS NOT NULL AND reserved_quantity=0))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS order_cash_reduction (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    order_id BIGINT UNSIGNED NOT NULL,
    reduction_ref CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    payload JSON NOT NULL,
    phase VARCHAR(16) NOT NULL,
    terminal_ref CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    PRIMARY KEY (account_key,order_id),
    UNIQUE KEY uq_cash_reduction_ref (reduction_ref),
    CONSTRAINT fk_cash_reduction_order FOREIGN KEY (order_id) REFERENCES orders(id),
    CHECK (phase IN ('RESERVED','SETTLED')),
    CHECK ((phase='RESERVED' AND terminal_ref IS NULL) OR (phase='SETTLED' AND terminal_ref IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS order_cash_close_lot (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    order_id BIGINT UNSIGNED NOT NULL,
    entry_order_id BIGINT UNSIGNED NOT NULL,
    fill_id BIGINT UNSIGNED NOT NULL,
    quantity DECIMAL(65,12) NOT NULL,
    active_quantity DECIMAL(65,12) NOT NULL,
    consumed_quantity DECIMAL(65,12) NOT NULL,
    PRIMARY KEY (account_key,order_id,fill_id),
    KEY idx_cash_close_execution (account_key,fill_id),
    CONSTRAINT fk_cash_close_allocation FOREIGN KEY (account_key,order_id) REFERENCES order_cash_reduction(account_key,order_id),
    CONSTRAINT fk_cash_close_entry FOREIGN KEY (entry_order_id) REFERENCES orders(id),
    CHECK (quantity>0 AND active_quantity BETWEEN 0 AND quantity AND consumed_quantity BETWEEN 0 AND active_quantity)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS order_cash_risk_release (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    order_id BIGINT UNSIGNED NOT NULL,
    evidence_ref CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    evidence_payload JSON NOT NULL,
    receipt JSON NOT NULL,
    receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (account_key,order_id),
    CONSTRAINT fk_cash_risk_release_order FOREIGN KEY (order_id) REFERENCES orders(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- ATI_OPTIONS_V9_NATIVE_DISPATCH_END

-- ATI_OPTIONS_V9_OPTION_DISPATCH_BEGIN
ALTER TABLE option_order_group
    ADD COLUMN IF NOT EXISTS dispatch_receipt JSON NULL,
    ADD COLUMN IF NOT EXISTS dispatch_receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL;

CREATE TABLE IF NOT EXISTS broker_option_dispatch (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    group_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    command_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    client_order_id VARCHAR(48) COLLATE utf8mb4_bin NOT NULL,
    command_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    request_payload JSON NOT NULL,
    native_payload JSON NOT NULL,
    approval_payload JSON NOT NULL,
    phase VARCHAR(16) NOT NULL,
    receipt_payload JSON NULL,
    receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    PRIMARY KEY (account_key,group_id),
    UNIQUE KEY uq_option_dispatch_command (account_key,command_id),
    UNIQUE KEY uq_option_dispatch_client (account_key,client_order_id),
    CHECK (phase IN ('SENDING','ACKNOWLEDGED','UNKNOWN')),
    CHECK ((phase='ACKNOWLEDGED' AND receipt_payload IS NOT NULL AND receipt_hash IS NOT NULL)
        OR (phase<>'ACKNOWLEDGED' AND receipt_payload IS NULL AND receipt_hash IS NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
ALTER TABLE broker_option_dispatch
    ADD COLUMN IF NOT EXISTS prepared_native_payload JSON NULL,
    ADD COLUMN IF NOT EXISTS prepared_native_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL;

CREATE TABLE IF NOT EXISTS broker_option_cancel (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    command_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_payload JSON NOT NULL,
    phase VARCHAR(16) NOT NULL,
    receipt_payload JSON NULL,
    receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    PRIMARY KEY (account_key,command_id),
    CHECK (phase IN ('SENDING','ACKNOWLEDGED','UNKNOWN'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

ALTER TABLE broker_option_cancel
    ADD COLUMN IF NOT EXISTS prepared_native_payload JSON NULL,
    ADD COLUMN IF NOT EXISTS prepared_native_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL;

-- ATI_OPTIONS_V9_OPTION_DISPATCH_END

-- ATI_OPTIONS_V9_PROTECTION_BEGIN
CREATE TABLE IF NOT EXISTS option_protection_session (
    session_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL PRIMARY KEY,
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    round_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    resource_version BIGINT UNSIGNED NOT NULL,
    status VARCHAR(32) NOT NULL,
    payload JSON NOT NULL,
    payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    UNIQUE KEY uq_protection_round (round_id),
    KEY ix_protection_account (account_key),
    KEY ix_protection_recovery (status,session_id),
    CONSTRAINT fk_protection_budget FOREIGN KEY (account_key) REFERENCES account_exposure_budget(account_key),
    CHECK (resource_version>=1),
    CHECK (status IN ('PREPARED','ARMED','EXIT_REQUESTED','EXIT_WORKING','RECOVERING','RESIDUAL_EXPOSURE','FLAT_PENDING_RECONCILE','CLOSED'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE IF NOT EXISTS option_protection_command (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    operation VARCHAR(32) NOT NULL,
    request_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    request_payload JSON NOT NULL,
    receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    receipt JSON NOT NULL,
    created_at DATETIME(6) NOT NULL,
    PRIMARY KEY (account_key,command_id),
    CONSTRAINT fk_protection_command_budget FOREIGN KEY (account_key) REFERENCES account_exposure_budget(account_key),
    CONSTRAINT ck_protection_command_operation CHECK (operation IN ('PREPARE','TIGHTEN','REQUEST_CLOSE',
        'OVERNIGHT_APPROVE','REVISE_PRICES','TRAIL_MODE_CHANGED','HOLDING_REVISED'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
-- Upgrade the original anonymous check without rewriting any retained receipt.
ALTER TABLE option_protection_command DROP CONSTRAINT IF EXISTS CONSTRAINT_1;
ALTER TABLE option_protection_command
    DROP CONSTRAINT IF EXISTS ck_protection_command_operation,
    ADD CONSTRAINT ck_protection_command_operation CHECK (operation IN ('PREPARE','TIGHTEN','REQUEST_CLOSE',
        'OVERNIGHT_APPROVE','REVISE_PRICES','TRAIL_MODE_CHANGED','HOLDING_REVISED'));

CREATE TABLE IF NOT EXISTS option_entry_replacement (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    previous_group_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    request_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    previous_reservation JSON NOT NULL,
    receipt JSON NOT NULL,
    receipt_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    created_at DATETIME(6) NOT NULL,
    PRIMARY KEY (account_key,command_id),
    UNIQUE KEY uq_entry_replacement_previous (account_key,previous_group_id),
    CONSTRAINT fk_entry_replacement_budget FOREIGN KEY (account_key) REFERENCES account_exposure_budget(account_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
CREATE TABLE IF NOT EXISTS option_entry_resolution (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    round_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    request_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    payload JSON NOT NULL,
    payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    PRIMARY KEY (account_key,command_id),
    UNIQUE KEY uq_entry_resolution_round (account_key,round_id),
    FOREIGN KEY (account_key) REFERENCES account_exposure_budget(account_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
-- ATI_OPTIONS_V9_PROTECTION_END


-- ATI_OPTIONS_V9_LIFECYCLE_EVIDENCE_BEGIN
CREATE TABLE IF NOT EXISTS broker_option_lifecycle_account (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
CREATE TABLE IF NOT EXISTS broker_option_lifecycle_revision (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    activity_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    revision BIGINT UNSIGNED NOT NULL,
    native_status VARCHAR(16) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    raw_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    payload JSON NOT NULL,
    received_at DATETIME(6) NOT NULL DEFAULT UTC_TIMESTAMP(6),
    PRIMARY KEY (account_key,activity_key,revision),
    UNIQUE KEY uq_lifecycle_native_proof (account_key,activity_key,raw_hash),
    CHECK (revision>=1)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
CREATE TABLE IF NOT EXISTS broker_option_flex_trade_cancel (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    cancellation_id CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    receipt_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    file_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    execution_family VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    native_revision BIGINT UNSIGNED NOT NULL,
    published_revision BIGINT UNSIGNED NULL,
    proof_payload JSON NOT NULL,
    proof_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    PRIMARY KEY (account_key,cancellation_id),
    UNIQUE KEY uq_flex_trade_cancel_receipt (receipt_id),
    KEY ix_flex_trade_cancel_family (account_key,execution_family),
    CHECK (native_revision>=1),
    CHECK (published_revision IS NULL OR published_revision=native_revision+1)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
CREATE TABLE IF NOT EXISTS broker_option_flex_request (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    source_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    reference_code VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin NULL,
    updated_at DATETIME(6) NOT NULL DEFAULT UTC_TIMESTAMP(6),
    PRIMARY KEY (account_key, source_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
CREATE TABLE IF NOT EXISTS broker_option_lifecycle_evidence (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    raw_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    observed_scope JSON NOT NULL,
    raw_payload MEDIUMBLOB NOT NULL,
    received_at DATETIME(6) NOT NULL DEFAULT UTC_TIMESTAMP(6),
    PRIMARY KEY (account_key, raw_hash)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
CREATE TABLE IF NOT EXISTS broker_option_flex_account (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
CREATE TABLE IF NOT EXISTS broker_option_flex_statement (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    file_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    query_name VARCHAR(255) NOT NULL,
    from_date DATE NOT NULL,
    to_date DATE NOT NULL,
    generated_local DATETIME NOT NULL,
    complete BOOLEAN NOT NULL,
    page_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    page_payload JSON NOT NULL,
    received_at DATETIME(6) NOT NULL DEFAULT UTC_TIMESTAMP(6),
    PRIMARY KEY (account_key,file_hash),
    KEY ix_flex_statement_latest (account_key,generated_local)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
CREATE TABLE IF NOT EXISTS broker_option_flex_revision (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    activity_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    revision BIGINT UNSIGNED NOT NULL,
    file_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    generated_local DATETIME NOT NULL,
    latest_seen_local DATETIME NULL,
    effective_date DATE NOT NULL,
    economics_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    payload JSON NOT NULL,
    PRIMARY KEY (account_key,activity_key,revision)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
ALTER TABLE broker_option_flex_revision ADD COLUMN IF NOT EXISTS latest_seen_local DATETIME NULL;
CREATE TABLE IF NOT EXISTS broker_option_flex_day (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    trade_date DATE NOT NULL,
    file_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    generated_local DATETIME NOT NULL,
    PRIMARY KEY (account_key,trade_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
CREATE TABLE IF NOT EXISTS broker_option_flex_fee (
  account_key CHAR(64) NOT NULL,
  observation_id CHAR(64) NOT NULL,
  receipt_id VARCHAR(128) NOT NULL,
  file_hash CHAR(64) NOT NULL,
  generated_local DATETIME NOT NULL,
  proof_payload LONGTEXT NOT NULL,
  proof_hash CHAR(64) NOT NULL,
  published_revision BIGINT NULL,
  PRIMARY KEY (account_key,observation_id),
  UNIQUE KEY uq_broker_option_flex_fee_receipt (receipt_id)
) ENGINE=InnoDB;
-- ATI_OPTIONS_V9_LIFECYCLE_EVIDENCE_END


-- ATI_OPTIONS_V9_ENTRY_POLICY_BEGIN
CREATE TABLE IF NOT EXISTS option_entry_policy_definition (
    account_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    policy_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
    revision BIGINT NOT NULL,
    definition_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    definition JSON NOT NULL,
    created_at DATETIME(6) NOT NULL DEFAULT UTC_TIMESTAMP(6),
    PRIMARY KEY (account_key,policy_id,revision),
    UNIQUE KEY uq_option_entry_policy_hash (definition_hash)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
-- ATI_OPTIONS_V9_ENTRY_POLICY_END

-- ATI_OPTIONS_V9_LOCAL_ORCHESTRATION_BEGIN
CREATE TABLE IF NOT EXISTS option_local_basket (
    basket_id VARCHAR(128) NOT NULL PRIMARY KEY,
    subject VARCHAR(128) NOT NULL,
    account_key CHAR(64) NOT NULL,
    context LONGTEXT NOT NULL,
    context_hash CHAR(64) NOT NULL,
    status VARCHAR(24) NOT NULL DEFAULT 'DRAFT',
    resource_version BIGINT NOT NULL DEFAULT 1,
    plan_version BIGINT NOT NULL DEFAULT 0,
    current_plan_id VARCHAR(128) NULL,
    created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    INDEX ix_option_local_basket_owner_created (subject,created_at,basket_id)
);
ALTER TABLE option_local_basket ADD COLUMN IF NOT EXISTS created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6);
ALTER TABLE option_local_basket ADD INDEX IF NOT EXISTS ix_option_local_basket_owner_created (subject,created_at,basket_id);
CREATE TABLE IF NOT EXISTS option_local_plan (
    plan_id VARCHAR(128) NOT NULL PRIMARY KEY,
    basket_id VARCHAR(128) NOT NULL,
    version BIGINT NOT NULL,
    payload LONGTEXT NOT NULL,
    payload_hash CHAR(64) NOT NULL,
    reference_snapshot LONGTEXT NULL,
    reference_snapshot_hash CHAR(64) NULL,
    UNIQUE KEY uq_option_local_plan_version (basket_id,version),
    FOREIGN KEY (basket_id) REFERENCES option_local_basket(basket_id)
);
ALTER TABLE option_local_plan ADD COLUMN IF NOT EXISTS reference_snapshot LONGTEXT NULL;
ALTER TABLE option_local_plan ADD COLUMN IF NOT EXISTS reference_snapshot_hash CHAR(64) NULL;
CREATE TABLE IF NOT EXISTS option_local_operation (
    operation_id CHAR(64) NOT NULL PRIMARY KEY,
    basket_id VARCHAR(128) NOT NULL,
    kind VARCHAR(24) NOT NULL,
    request_hash CHAR(64) NOT NULL,
    receipt LONGTEXT NOT NULL,
    receipt_hash CHAR(64) NOT NULL,
    FOREIGN KEY (basket_id) REFERENCES option_local_basket(basket_id)
);
CREATE TABLE IF NOT EXISTS option_local_round (
    round_id VARCHAR(128) NOT NULL PRIMARY KEY,
    basket_id VARCHAR(128) NOT NULL,
    trade_date DATE NOT NULL,
    round_no BIGINT NOT NULL,
    active_basket_id VARCHAR(128) NULL,
    state VARCHAR(24) NOT NULL DEFAULT 'PREPARING',
    resource_version BIGINT NOT NULL DEFAULT 1,
    entry_counted BOOLEAN NOT NULL DEFAULT TRUE,
    payload LONGTEXT NOT NULL,
    payload_hash CHAR(64) NOT NULL,
    created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    UNIQUE KEY uq_option_local_active_round (active_basket_id),
    UNIQUE KEY uq_option_local_round_number (basket_id,round_no),
    FOREIGN KEY (basket_id) REFERENCES option_local_basket(basket_id)
);
ALTER TABLE option_local_round ADD COLUMN IF NOT EXISTS resource_version BIGINT NOT NULL DEFAULT 1;
ALTER TABLE option_local_round ADD COLUMN IF NOT EXISTS entry_counted BOOLEAN NOT NULL DEFAULT TRUE;
CREATE TABLE IF NOT EXISTS option_local_day (
    basket_id VARCHAR(128) NOT NULL,
    trade_date DATE NOT NULL,
    auto_claimed BOOLEAN NOT NULL DEFAULT FALSE,
    suppressed_by_user BOOLEAN NOT NULL DEFAULT FALSE,
    active_grant_id VARCHAR(128) NULL,
    PRIMARY KEY (basket_id,trade_date),
    FOREIGN KEY (basket_id) REFERENCES option_local_basket(basket_id)
);
CREATE TABLE IF NOT EXISTS option_local_grant (
    grant_id VARCHAR(128) NOT NULL PRIMARY KEY,
    basket_id VARCHAR(128) NOT NULL,
    trade_date DATE NOT NULL,
    plan_id VARCHAR(128) NOT NULL,
    status VARCHAR(24) NOT NULL DEFAULT 'AVAILABLE',
    resource_version BIGINT NOT NULL DEFAULT 1,
    payload LONGTEXT NOT NULL,
    payload_hash CHAR(64) NOT NULL,
    created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    FOREIGN KEY (basket_id) REFERENCES option_local_basket(basket_id),
    FOREIGN KEY (plan_id) REFERENCES option_local_plan(plan_id)
);
CREATE TABLE IF NOT EXISTS option_local_control (
    control_id CHAR(64) NOT NULL PRIMARY KEY,
    round_id VARCHAR(128) NOT NULL,
    basket_id VARCHAR(128) NOT NULL,
    phase VARCHAR(32) NOT NULL DEFAULT 'PENDING',
    resource_version BIGINT NOT NULL DEFAULT 1,
    payload LONGTEXT NOT NULL,
    payload_hash CHAR(64) NOT NULL,
    created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    FOREIGN KEY (round_id) REFERENCES option_local_round(round_id),
    FOREIGN KEY (basket_id) REFERENCES option_local_basket(basket_id)
);
CREATE TABLE IF NOT EXISTS option_local_draft (
    basket_id VARCHAR(128) NOT NULL PRIMARY KEY,
    payload LONGTEXT NOT NULL,
    payload_hash CHAR(64) NOT NULL,
    FOREIGN KEY (basket_id) REFERENCES option_local_basket(basket_id)
);
CREATE TABLE IF NOT EXISTS option_local_proposal (
    proposal_id CHAR(64) NOT NULL PRIMARY KEY,
    basket_id VARCHAR(128) NOT NULL,
    payload LONGTEXT NOT NULL,
    payload_hash CHAR(64) NOT NULL,
    FOREIGN KEY (basket_id) REFERENCES option_local_basket(basket_id)
);
CREATE TABLE IF NOT EXISTS option_local_performance (
    round_id VARCHAR(128) NOT NULL PRIMARY KEY,
    basket_id VARCHAR(128) NOT NULL,
    revision BIGINT NOT NULL DEFAULT 0,
    payload LONGTEXT NULL,
    payload_hash CHAR(64) NULL,
    observed_at DATETIME(6) NULL,
    source_as_of DATETIME(6) NULL,
    last_error VARCHAR(128) NULL,
    next_attempt_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    lease_token VARCHAR(36) NULL,
    lease_until DATETIME(6) NULL,
    INDEX option_local_performance_due (next_attempt_at,round_id),
    FOREIGN KEY (round_id) REFERENCES option_local_round(round_id),
    FOREIGN KEY (basket_id) REFERENCES option_local_basket(basket_id)
);
CREATE TABLE IF NOT EXISTS option_local_template (
    subject VARCHAR(128) NOT NULL,
    template_id VARCHAR(128) NOT NULL,
    version BIGINT NOT NULL,
    payload LONGTEXT NOT NULL,
    payload_hash CHAR(64) NOT NULL,
    source_envelope LONGTEXT NULL,
    source_envelope_hash CHAR(64) NULL,
    installed_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (subject,template_id,version)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
CREATE TABLE IF NOT EXISTS option_local_template_install (
    operation_id CHAR(64) NOT NULL PRIMARY KEY,
    request_hash CHAR(64) NOT NULL,
    jti CHAR(64) NOT NULL,
    subject VARCHAR(128) NOT NULL,
    receipt LONGTEXT NULL,
    receipt_hash CHAR(64) NULL,
    UNIQUE KEY uq_option_template_jti (subject,jti)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

ALTER TABLE option_local_template ADD COLUMN IF NOT EXISTS source_envelope LONGTEXT NULL;
ALTER TABLE option_local_template ADD COLUMN IF NOT EXISTS source_envelope_hash CHAR(64) NULL;
-- ATI_OPTIONS_V9_LOCAL_ORCHESTRATION_END

-- ATI_OPTIONS_V9_LOCAL_IMPORTS_BEGIN
CREATE TABLE IF NOT EXISTS option_local_import (
    import_id CHAR(64) NOT NULL PRIMARY KEY,
    replay_key CHAR(64) NOT NULL UNIQUE,
    subject VARCHAR(128) NOT NULL,
    bundle_hash CHAR(64) NOT NULL,
    status VARCHAR(32) NOT NULL DEFAULT 'RECEIVED',
    resource_version BIGINT NOT NULL DEFAULT 1,
    payload LONGTEXT NOT NULL,
    payload_hash CHAR(64) NOT NULL,
    created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
);
CREATE TABLE IF NOT EXISTS option_local_import_operation (
    operation_id CHAR(64) NOT NULL PRIMARY KEY,
    import_id CHAR(64) NULL,
    kind VARCHAR(24) NOT NULL,
    request_hash CHAR(64) NOT NULL,
    receipt LONGTEXT NULL,
    receipt_hash CHAR(64) NULL,
    FOREIGN KEY (import_id) REFERENCES option_local_import(import_id)
);
CREATE TABLE IF NOT EXISTS option_local_import_review (
    import_id CHAR(64) NOT NULL,
    review_version BIGINT NOT NULL,
    payload LONGTEXT NOT NULL,
    payload_hash CHAR(64) NOT NULL,
    PRIMARY KEY (import_id,review_version),
    FOREIGN KEY (import_id) REFERENCES option_local_import(import_id)
);
CREATE TABLE IF NOT EXISTS option_local_origin (
    source_key CHAR(64) NOT NULL PRIMARY KEY,
    basket_id VARCHAR(128) NOT NULL UNIQUE,
    payload LONGTEXT NOT NULL,
    payload_hash CHAR(64) NOT NULL,
    FOREIGN KEY (basket_id) REFERENCES option_local_basket(basket_id)
);
CREATE TABLE IF NOT EXISTS option_local_import_quarantine (
    conflict_id CHAR(64) NOT NULL PRIMARY KEY,
    subject VARCHAR(128) NOT NULL,
    payload LONGTEXT NOT NULL,
    payload_hash CHAR(64) NOT NULL
);
CREATE TABLE IF NOT EXISTS option_local_outbox (
    event_id VARCHAR(128) NOT NULL PRIMARY KEY,
    kind VARCHAR(32) NOT NULL,
    payload LONGTEXT NOT NULL,
    payload_hash CHAR(64) NOT NULL,
    created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
);
CREATE TABLE IF NOT EXISTS option_local_event_cursor (
    subject VARCHAR(128) NOT NULL PRIMARY KEY,
    sequence BIGINT NOT NULL DEFAULT 0
);
CREATE TABLE IF NOT EXISTS option_local_event (
    subject VARCHAR(128) NOT NULL,
    sequence BIGINT NOT NULL,
    event_id CHAR(64) NOT NULL UNIQUE,
    payload LONGTEXT NOT NULL,
    payload_hash CHAR(64) NOT NULL,
    PRIMARY KEY (subject,sequence),
    FOREIGN KEY (subject) REFERENCES option_local_event_cursor(subject)
);
CREATE TABLE IF NOT EXISTS option_local_delivery (
    event_id VARCHAR(128) NOT NULL PRIMARY KEY,
    receipt_hash CHAR(64) NOT NULL,
    ack LONGTEXT NULL,
    ack_hash CHAR(64) NULL,
    last_error VARCHAR(128) NULL,
    next_attempt_at DATETIME(6) NULL,
    FOREIGN KEY (event_id) REFERENCES option_local_outbox(event_id)
);
CREATE TABLE IF NOT EXISTS option_local_exchange_pull (
    scope_hash CHAR(64) NOT NULL PRIMARY KEY,
    subject VARCHAR(128) NOT NULL,
    page_cursor TEXT NULL,
    next_attempt_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    lease_token VARCHAR(36) NULL,
    lease_until DATETIME(6) NULL,
    last_error VARCHAR(128) NULL
);
CREATE TABLE IF NOT EXISTS option_local_exchange_pull_item (
    scope_hash CHAR(64) NOT NULL,
    bundle_id VARCHAR(128) NOT NULL,
    bundle_hash CHAR(64) NOT NULL,
    state VARCHAR(32) NOT NULL DEFAULT 'DISCOVERED',
    summary LONGTEXT NOT NULL,
    summary_hash CHAR(64) NOT NULL,
    envelope LONGTEXT NULL,
    envelope_hash CHAR(64) NULL,
    import_id CHAR(64) NULL,
    last_error VARCHAR(128) NULL,
    next_attempt_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (scope_hash,bundle_id),
    KEY option_local_exchange_pending (scope_hash,state,next_attempt_at),
    FOREIGN KEY (scope_hash) REFERENCES option_local_exchange_pull(scope_hash),
    FOREIGN KEY (import_id) REFERENCES option_local_import(import_id)
);
CREATE TABLE IF NOT EXISTS option_local_research_consent (
    scope_hash CHAR(64) NOT NULL PRIMARY KEY,
    subject VARCHAR(128) NOT NULL,
    resource_version BIGINT NOT NULL DEFAULT 0,
    payload LONGTEXT NULL,
    payload_hash CHAR(64) NULL,
    ack LONGTEXT NULL,
    ack_hash CHAR(64) NULL,
    last_error VARCHAR(128) NULL,
    next_attempt_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    lease_token VARCHAR(36) NULL,
    lease_until DATETIME(6) NULL
);
CREATE TABLE IF NOT EXISTS option_local_research_consent_version (
    operation_id CHAR(64) NOT NULL PRIMARY KEY,
    scope_hash CHAR(64) NOT NULL,
    revision BIGINT NOT NULL,
    request_hash CHAR(64) NOT NULL,
    payload LONGTEXT NOT NULL,
    payload_hash CHAR(64) NOT NULL,
    receipt LONGTEXT NOT NULL,
    receipt_hash CHAR(64) NOT NULL,
    ack LONGTEXT NULL,
    ack_hash CHAR(64) NULL,
    UNIQUE KEY option_local_consent_revision (scope_hash,revision),
    FOREIGN KEY (scope_hash) REFERENCES option_local_research_consent(scope_hash)
);
CREATE TABLE IF NOT EXISTS option_local_research_round (
    scope_hash CHAR(64) NOT NULL,
    round_id VARCHAR(128) NOT NULL,
    revision BIGINT NOT NULL DEFAULT 0,
    evidence_hash CHAR(64) NULL,
    last_error VARCHAR(128) NULL,
    next_attempt_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (scope_hash,round_id),
    FOREIGN KEY (scope_hash) REFERENCES option_local_research_consent(scope_hash),
    FOREIGN KEY (round_id) REFERENCES option_local_round(round_id)
);
CREATE TABLE IF NOT EXISTS option_local_research_outbox (
    batch_id CHAR(64) NOT NULL PRIMARY KEY,
    scope_hash CHAR(64) NOT NULL,
    round_id VARCHAR(128) NOT NULL,
    revision BIGINT NOT NULL,
    consent_revision BIGINT NOT NULL,
    payload LONGTEXT NOT NULL,
    payload_hash CHAR(64) NOT NULL,
    state VARCHAR(32) NOT NULL DEFAULT 'PENDING',
    ack LONGTEXT NULL,
    ack_hash CHAR(64) NULL,
    last_error VARCHAR(128) NULL,
    next_attempt_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    UNIQUE KEY option_local_sample_revision (scope_hash,round_id,revision),
    KEY option_local_research_pending (scope_hash,state,next_attempt_at),
    FOREIGN KEY (scope_hash) REFERENCES option_local_research_consent(scope_hash),
    FOREIGN KEY (round_id) REFERENCES option_local_round(round_id)
);
-- ATI_OPTIONS_V9_LOCAL_IMPORTS_END
-- Append-only report evidence, independent of mutable candidates and trace retention.
-- This file provisions schema only. No historical rows or empty scans are backfilled.
CREATE TABLE IF NOT EXISTS screeners_report_scan_days (
    day_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    screener_id VARCHAR(191) NOT NULL,
    definition_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    session_date DATE NOT NULL,
    plan_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    plan_json LONGTEXT NOT NULL CHECK (JSON_VALID(plan_json)),
    archived_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (day_key),
    UNIQUE KEY uq_report_scan_plan (screener_id, definition_hash, session_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS screeners_report_scan_revisions (
    day_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    logical_scan_id CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    revision INT UNSIGNED NOT NULL CHECK (revision > 0),
    scheduled_at DATETIME(6) NOT NULL,
    available_at DATETIME(6) NOT NULL,
    status ENUM('COMPLETE', 'COMPLETE_EMPTY', 'PARTIAL', 'FAILED') NOT NULL,
    content_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    event_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    scan_json LONGTEXT NOT NULL CHECK (JSON_VALID(scan_json)),
    archived_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (day_key, logical_scan_id, revision),
    UNIQUE KEY uq_report_scan_slot_revision (day_key, scheduled_at, revision),
    UNIQUE KEY uq_report_scan_event (day_key, logical_scan_id, event_hash),
    CONSTRAINT fk_report_scan_day FOREIGN KEY (day_key)
        REFERENCES screeners_report_scan_days(day_key) ON DELETE RESTRICT ON UPDATE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
