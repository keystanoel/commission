PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS branches (
    branch_id INTEGER PRIMARY KEY AUTOINCREMENT,
    branch_code TEXT NOT NULL UNIQUE,
    branch_name TEXT NOT NULL,
    location TEXT,
    is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS service_numbers (
    service_number_id INTEGER PRIMARY KEY AUTOINCREMENT,
    branch_id INTEGER NOT NULL REFERENCES branches(branch_id) ON DELETE RESTRICT,
    service_type TEXT NOT NULL CHECK (service_type IN ('AGNTFLTIN','AGNTFLTOUT','INTRAC2C','C2CSL')),
    service_number TEXT NOT NULL UNIQUE,
    is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    UNIQUE(branch_id, service_type),
    CHECK (
      length(service_number) = 10
      AND service_number NOT GLOB '*[^0-9]*'
      AND (substr(service_number,1,3) = '098' OR substr(service_number,1,3) = '099')
    )
);

CREATE TABLE IF NOT EXISTS commission_rule_source (
    source_row_id INTEGER PRIMARY KEY AUTOINCREMENT,
    commission_range_id TEXT,
    slab_code TEXT,
    payer_category_code TEXT,
    payee_category_code TEXT,
    end_range REAL,
    start_range REAL,
    fixed_commission REAL,
    pct_commission REAL,
    payer_provider_id TEXT,
    payee_provider_id TEXT,
    payer_payment_type_id TEXT,
    payee_payment_type_id TEXT,
    payer_bank_id TEXT,
    payee_bank_id TEXT,
    payer_payment_method_type TEXT,
    payee_payment_method_type TEXT,
    payee_type TEXT,
    payer_type TEXT,
    payer_grade_code TEXT,
    payee_grade_code TEXT,
    service_type TEXT NOT NULL,
    imported_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS commission_bands (
    band_id INTEGER PRIMARY KEY AUTOINCREMENT,
    service_type TEXT NOT NULL CHECK (service_type IN ('AGNTFLTIN','AGNTFLTOUT','INTRAC2C','C2CSL')),
    start_range REAL NOT NULL,
    end_range REAL NOT NULL,
    fixed_commission REAL NOT NULL DEFAULT 0,
    pct_commission REAL NOT NULL DEFAULT 0,
    source_row_count INTEGER NOT NULL DEFAULT 1,
    is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
    CHECK (start_range <= end_range),
    UNIQUE(service_type, start_range, end_range, fixed_commission, pct_commission)
);

CREATE TABLE IF NOT EXISTS app_users (
    user_id INTEGER PRIMARY KEY AUTOINCREMENT,
    username TEXT NOT NULL UNIQUE,
    full_name TEXT NOT NULL,
    email TEXT UNIQUE,
    password_hash TEXT,
    role TEXT NOT NULL CHECK (role IN ('OWNER','MANAGER','STAFF')),
    is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
    created_by INTEGER REFERENCES app_users(user_id) ON DELETE SET NULL,
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    last_login_at TEXT
);

CREATE TABLE IF NOT EXISTS user_branch_access (
    user_id INTEGER NOT NULL REFERENCES app_users(user_id) ON DELETE CASCADE,
    branch_id INTEGER NOT NULL REFERENCES branches(branch_id) ON DELETE CASCADE,
    PRIMARY KEY (user_id, branch_id)
);

CREATE TABLE IF NOT EXISTS transactions (
    transaction_id INTEGER PRIMARY KEY AUTOINCREMENT,
    transaction_ref TEXT UNIQUE,
    branch_id INTEGER NOT NULL REFERENCES branches(branch_id) ON DELETE RESTRICT,
    service_number_id INTEGER NOT NULL REFERENCES service_numbers(service_number_id) ON DELETE RESTRICT,
    service_type TEXT NOT NULL CHECK (service_type IN ('AGNTFLTIN','AGNTFLTOUT','INTRAC2C','C2CSL')),
    transaction_amount REAL NOT NULL CHECK (transaction_amount > 0),
    expected_commission REAL NOT NULL CHECK (expected_commission >= 0),
    commission_band_id INTEGER REFERENCES commission_bands(band_id) ON DELETE SET NULL,
    transaction_date TEXT NOT NULL,
    captured_by INTEGER REFERENCES app_users(user_id) ON DELETE SET NULL,
    notes TEXT,
    status TEXT NOT NULL DEFAULT 'POSTED' CHECK (status IN ('POSTED','VOIDED','REVIEW')),
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS daily_commission (
    daily_commission_id INTEGER PRIMARY KEY AUTOINCREMENT,
    branch_id INTEGER NOT NULL REFERENCES branches(branch_id) ON DELETE RESTRICT,
    service_number_id INTEGER REFERENCES service_numbers(service_number_id) ON DELETE RESTRICT,
    report_date TEXT NOT NULL,
    expected_commission REAL NOT NULL DEFAULT 0,
    reported_commission REAL,
    expected_balance REAL,
    reported_balance REAL,
    commission_difference REAL,
    balance_difference REAL,
    reconciliation_status TEXT NOT NULL DEFAULT 'PENDING'
      CHECK (reconciliation_status IN ('PENDING','MATCHED','MISMATCHED')),
    comments TEXT,
    entered_by INTEGER REFERENCES app_users(user_id) ON DELETE SET NULL,
    entered_at TEXT NOT NULL DEFAULT (datetime('now')),
    UNIQUE(branch_id, service_number_id, report_date)
);

CREATE TABLE IF NOT EXISTS daily_balances (
    daily_balance_id INTEGER PRIMARY KEY AUTOINCREMENT,
    branch_id INTEGER NOT NULL REFERENCES branches(branch_id) ON DELETE RESTRICT,
    service_number_id INTEGER NOT NULL REFERENCES service_numbers(service_number_id) ON DELETE RESTRICT,
    balance_date TEXT NOT NULL,
    closing_balance REAL NOT NULL,
    reported_by INTEGER REFERENCES app_users(user_id) ON DELETE SET NULL,
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    UNIQUE(service_number_id, balance_date)
);

CREATE TABLE IF NOT EXISTS audit_logs (
    audit_id INTEGER PRIMARY KEY AUTOINCREMENT,
    event_time TEXT NOT NULL DEFAULT (datetime('now')),
    user_id INTEGER REFERENCES app_users(user_id) ON DELETE SET NULL,
    branch_id INTEGER REFERENCES branches(branch_id) ON DELETE SET NULL,
    entity_type TEXT NOT NULL,
    entity_id TEXT,
    action TEXT NOT NULL,
    details TEXT
);

CREATE TABLE IF NOT EXISTS password_reset_otps (
    otp_id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id INTEGER NOT NULL REFERENCES app_users(user_id) ON DELETE CASCADE,
    otp_hash TEXT NOT NULL,
    expires_at TEXT NOT NULL,
    used_at TEXT,
    created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE INDEX IF NOT EXISTS idx_transactions_date_branch ON transactions(transaction_date, branch_id);
CREATE INDEX IF NOT EXISTS idx_transactions_number_date ON transactions(service_number_id, transaction_date);
CREATE INDEX IF NOT EXISTS idx_daily_commission_date ON daily_commission(report_date, branch_id);
CREATE INDEX IF NOT EXISTS idx_audit_event_time ON audit_logs(event_time);
CREATE INDEX IF NOT EXISTS idx_rules_service_range ON commission_bands(service_type, start_range, end_range);

CREATE VIEW IF NOT EXISTS v_service_number_directory AS
SELECT b.branch_code, b.branch_name, sn.service_type,
       CASE sn.service_type
         WHEN 'AGNTFLTIN' THEN 'Offload'
         WHEN 'AGNTFLTOUT' THEN 'Load Agent'
         WHEN 'INTRAC2C' THEN 'Agent same Level'
         WHEN 'C2CSL' THEN 'Agent Self (Within Franchisee)'
       END AS service_name,
       sn.service_number, sn.is_active
FROM service_numbers sn
JOIN branches b ON b.branch_id = sn.branch_id;

CREATE VIEW IF NOT EXISTS v_transaction_history AS
SELECT t.transaction_id, t.transaction_ref, b.branch_code, b.branch_name,
       sn.service_number,
       CASE t.service_type
         WHEN 'AGNTFLTIN' THEN 'Offload'
         WHEN 'AGNTFLTOUT' THEN 'Load Agent'
         WHEN 'INTRAC2C' THEN 'Agent same Level'
         WHEN 'C2CSL' THEN 'Agent Self (Within Franchisee)'
       END AS service_name,
       t.transaction_amount, t.expected_commission, t.transaction_date,
       t.status, u.username AS captured_by, t.notes
FROM transactions t
JOIN branches b ON b.branch_id = t.branch_id
JOIN service_numbers sn ON sn.service_number_id = t.service_number_id
LEFT JOIN app_users u ON u.user_id = t.captured_by;

CREATE VIEW IF NOT EXISTS v_daily_reconciliation AS
SELECT dc.daily_commission_id, b.branch_code, b.branch_name,
       sn.service_number,
       CASE sn.service_type
         WHEN 'AGNTFLTIN' THEN 'Offload'
         WHEN 'AGNTFLTOUT' THEN 'Load Agent'
         WHEN 'INTRAC2C' THEN 'Agent same Level'
         WHEN 'C2CSL' THEN 'Agent Self (Within Franchisee)'
       END AS service_name,
       dc.report_date, dc.expected_commission, dc.reported_commission,
       dc.expected_balance, dc.reported_balance,
       dc.commission_difference, dc.balance_difference,
       dc.reconciliation_status, dc.comments
FROM daily_commission dc
JOIN branches b ON b.branch_id = dc.branch_id
LEFT JOIN service_numbers sn ON sn.service_number_id = dc.service_number_id;

CREATE TRIGGER IF NOT EXISTS trg_service_number_branch_match
BEFORE INSERT ON transactions
BEGIN
  SELECT CASE WHEN
    (SELECT branch_id FROM service_numbers WHERE service_number_id = NEW.service_number_id) <> NEW.branch_id
    OR (SELECT service_type FROM service_numbers WHERE service_number_id = NEW.service_number_id) <> NEW.service_type
  THEN RAISE(ABORT, 'Transaction branch/service must match mapped service number') END;
END;

CREATE TRIGGER IF NOT EXISTS trg_service_number_branch_match_update
BEFORE UPDATE OF branch_id, service_number_id, service_type ON transactions
BEGIN
  SELECT CASE WHEN
    (SELECT branch_id FROM service_numbers WHERE service_number_id = NEW.service_number_id) <> NEW.branch_id
    OR (SELECT service_type FROM service_numbers WHERE service_number_id = NEW.service_number_id) <> NEW.service_type
  THEN RAISE(ABORT, 'Transaction branch/service must match mapped service number') END;
END;

CREATE TRIGGER IF NOT EXISTS trg_audit_transaction_insert
AFTER INSERT ON transactions
BEGIN
  INSERT INTO audit_logs(branch_id, entity_type, entity_id, action, details)
  VALUES(NEW.branch_id, 'TRANSACTION', CAST(NEW.transaction_id AS TEXT), 'INSERT',
         'Transaction captured; service=' || NEW.service_type || '; amount=' || NEW.transaction_amount);
END;

CREATE TRIGGER IF NOT EXISTS trg_audit_transaction_update
AFTER UPDATE ON transactions
BEGIN
  INSERT INTO audit_logs(branch_id, entity_type, entity_id, action, details)
  VALUES(NEW.branch_id, 'TRANSACTION', CAST(NEW.transaction_id AS TEXT), 'UPDATE',
         'Transaction updated; status=' || NEW.status || '; amount=' || NEW.transaction_amount);
END;

CREATE TRIGGER IF NOT EXISTS trg_audit_transaction_delete
AFTER DELETE ON transactions
BEGIN
  INSERT INTO audit_logs(branch_id, entity_type, entity_id, action, details)
  VALUES(OLD.branch_id, 'TRANSACTION', CAST(OLD.transaction_id AS TEXT), 'DELETE',
         'Transaction deleted; amount=' || OLD.transaction_amount);
END;
