AIRTEL MONEY COMMISSION WORKSPACE — STANDALONE DATABASE
======================================================

Database file: airtel_money_commission.db
Format: SQLite 3
Schema version: 1
Integrity check: ok

WHAT IS INCLUDED
- Branches and service-number mappings (four service types per branch).
- 10-digit service-number validation: numbers must start with 098 or 099.
- Commission source table containing the original CSV rows.
- Distinct commission bands for calculation. Duplicate payer/payee variants are
  retained in the source table but are NOT summed as separate commissions.
- Transactions, daily commission reconciliation, daily balances.
- Users, branch access, password-reset OTP hash records, and audit logs.
- Views for service-number directory, transaction history, and daily reconciliation.

INITIAL DATA
- Commission source rows imported: 130
- Distinct calculation bands: 11
- Branches: none yet
- Transactions: none yet

IMPORTANT COMMISSION-RULE NOTE
The imported source CSV contains the following distinct amount bands:
- Offload (AGNTFLTIN): 1
- Load Agent (AGNTFLTOUT): 4
- Agent same Level (INTRAC2C): 5
- Agent Self (Within Franchisee) (C2CSL): 1

This reflects the supplied CSV exactly after deduplicating rows that differ only
by payer/payee variants. It does not force Agent same Level into two bands,
because the supplied CSV currently resolves to five distinct rate/range bands.
Please verify the business rule before using it for live settlement.

HOW TO USE
- Open this file with a SQLite client such as DB Browser for SQLite, SQLiteStudio,
  or the sqlite3 command-line tool.
- The application can connect to this file using a SQLite driver.
- The database is a local standalone file. It does not itself provide network
  access, concurrent multi-user hosting, encrypted storage, application login,
  email delivery, or role enforcement. Those require application/backend logic.
- Keep backups. Do not store the only copy on a shared or public computer.

SERVICE TYPE LABELS
AGNTFLTIN = Offload
AGNTFLTOUT = Load Agent
INTRAC2C = Agent same Level
C2CSL = Agent Self (Within Franchisee)

The companion SQL file contains the schema definition.
