
#!/usr/bin/env bash
set -Eeuo pipefail

# ============================================================
# NextOps - PostgreSQL Database Initialization & Data Ingestion
# ============================================================
#
# Features:
# 1. Creates the database if it does not exist.
# 2. Creates telemetry table and indexes if missing.
# 3. Inserts 100 NEW random telemetry records per execution.
# 4. Never deletes or overwrites existing telemetry records.
# 5. Supports manual execution and Azure DevOps pipelines.
#
# Required environment variables:
#   DB_USER
#   DB_PASSWORD
#
# Optional:
#   DB_NAME (default: nextops)
#   DB_HOST (default: NextOps Azure PostgreSQL server)
#   DB_PORT (default: 5432)
#
# ============================================================

set -o pipefail

# -----------------------------
# 1. Database Configuration
# -----------------------------

DB_HOST="${DB_HOST:-nextops-dev-psql-db.postgres.database.azure.com}"
DB_PORT="${DB_PORT:-5432}"
DB_SCHEMA="public"
DB_NAME="${DB_NAME:-nextops}"

# -----------------------------
# 2. Credentials
# -----------------------------

if [[ -z "${DB_USER:-}" ]]; then
    if [[ -t 0 ]]; then
        read -rp "PostgreSQL administrator username: " DB_USER
    else
        echo "ERROR: DB_USER environment variable is required."
        exit 1
    fi
fi

if [[ -z "${DB_PASSWORD:-}" ]]; then
    if [[ -t 0 ]]; then
        read -rsp "PostgreSQL administrator password: " DB_PASSWORD
        echo
    else
        echo "ERROR: DB_PASSWORD environment variable is required."
        exit 1
    fi
fi

# -----------------------------
# 3. Validate Configuration
# -----------------------------

if [[ ! "$DB_NAME" =~ ^[A-Za-z_][A-Za-z0-9_]{0,62}$ ]]; then
    echo "ERROR: Invalid database name."
    echo "Use letters, numbers and underscores (max 63 characters)."
    exit 1
fi

if ! command -v psql >/dev/null 2>&1; then
    echo "ERROR: PostgreSQL client (psql) is not installed."

    if [[ "$(uname -s)" == "Darwin" ]]; then
        echo "Install on macOS using: brew install libpq"
    elif [[ "$(uname -s)" == "Linux" ]]; then
        echo "Install on Ubuntu using: sudo apt-get install postgresql-client"
    fi

    exit 1
fi

# -----------------------------
# 4. PostgreSQL Connection
# -----------------------------

export PGPASSWORD="$DB_PASSWORD"
export PGSSLMODE="require"
export PGCONNECT_TIMEOUT="15"

# Clean up credentials when script exits.
cleanup() {
    unset PGPASSWORD DB_PASSWORD
}

trap cleanup EXIT

echo
echo "============================================================"
echo " NextOps PostgreSQL Data Ingestion"
echo "============================================================"
echo " PostgreSQL Host : $DB_HOST"
echo " Database        : $DB_NAME"
echo " Schema          : $DB_SCHEMA"
echo " Records/Run     : 100"
echo "============================================================"
echo

# -----------------------------
# 5. Ensure Database Exists
# -----------------------------

echo "[1/3] Checking database existence..."

psql -X -v ON_ERROR_STOP=1 \
    -h "$DB_HOST" \
    -p "$DB_PORT" \
    -U "$DB_USER" \
    -d postgres \
    -v db_name="$DB_NAME" <<'SQL'

SELECT format('CREATE DATABASE %I', :'db_name')
WHERE NOT EXISTS (
    SELECT 1
    FROM pg_database
    WHERE datname = :'db_name'
)
\gexec

SQL

echo "Database is ready: $DB_NAME"

# -----------------------------
# 6. Create Schema and Table
# -----------------------------

echo
echo "[2/3] Ensuring telemetry table and indexes exist..."

psql -X -v ON_ERROR_STOP=1 \
    -h "$DB_HOST" \
    -p "$DB_PORT" \
    -U "$DB_USER" \
    -d "$DB_NAME" <<'SQL'

CREATE SCHEMA IF NOT EXISTS public;

CREATE TABLE IF NOT EXISTS public.telemetry (
    id BIGSERIAL PRIMARY KEY,

    device_id TEXT NOT NULL,

    device_type TEXT NOT NULL,

    refinery_region TEXT NOT NULL,

    temperature NUMERIC(10,2) NOT NULL,

    pressure NUMERIC(10,2) NOT NULL,

    flow_rate NUMERIC(10,2) NOT NULL,

    "timestamp" TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    component_metrics JSONB NOT NULL DEFAULT '{}'::jsonb
);

CREATE INDEX IF NOT EXISTS idx_telemetry_device_timestamp
    ON public.telemetry (device_id, "timestamp" DESC);

SQL

echo "Telemetry table and indexes are ready."

# -----------------------------
# 7. Insert 100 New Random Records
# -----------------------------

echo
echo "[3/3] Inserting 100 new telemetry records..."

psql -X -v ON_ERROR_STOP=1 \
    -h "$DB_HOST" \
    -p "$DB_PORT" \
    -U "$DB_USER" \
    -d "$DB_NAME" <<'SQL'

BEGIN;

INSERT INTO public.telemetry
(
    device_id,
    device_type,
    refinery_region,
    temperature,
    pressure,
    flow_rate,
    "timestamp",
    component_metrics
)

SELECT

    -- Random device between DEV-001 and DEV-050
    'DEV-' || lpad(
        (floor(random() * 50) + 1)::int::text,
        3,
        '0'
    ),

    -- Random equipment type
    CASE floor(random() * 3)::int
        WHEN 0 THEN 'Pump'
        WHEN 1 THEN 'Compressor'
        ELSE 'Valve'
    END,

    -- Random refinery region
    CASE floor(random() * 3)::int
        WHEN 0 THEN 'North'
        WHEN 1 THEN 'South'
        ELSE 'West'
    END,

    -- Temperature: 65 to 100
    round((65 + random() * 35)::numeric, 2),

    -- Pressure: 20 to 100
    round((20 + random() * 80)::numeric, 2),

    -- Flow rate: 100 to 500
    round((100 + random() * 400)::numeric, 2),

    -- Random timestamp within previous 24 hours
    NOW() - (random() * INTERVAL '24 hours'),

    -- Equipment component metrics
    jsonb_build_object(
        'vibration',
        round((random() * 10)::numeric, 2),

        'efficiency',
        round((70 + random() * 30)::numeric, 2)
    )

FROM generate_series(1, 100);

COMMIT;

-- Report the number of records inserted and database statistics.

SELECT
    COUNT(*) AS total_telemetry_records,

    COUNT(DISTINCT device_id) AS total_devices,

    MAX("timestamp") AS latest_reading,

    MIN("timestamp") AS oldest_reading

FROM public.telemetry;

SQL

# -----------------------------
# 8. Completion
# -----------------------------

echo
echo "============================================================"
echo " SUCCESS: DATA INGESTION COMPLETED"
echo "============================================================"
echo " Database          : $DB_NAME"
echo " Schema            : $DB_SCHEMA"
echo " Newly inserted    : 100 records"
echo " Existing records  : Preserved"
echo "============================================================"
echo
