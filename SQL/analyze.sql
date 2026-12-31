-- Hotel Revenue Dashboard: SQL analysis (mirrors python/analyze.py)
--
-- Runs on DuckDB, which reads the CSV directly, so there is no database to
-- set up. From the repository root:
--     pip install duckdb
--     python SQL/run_sql.py
-- GitHub Actions runs the same command (.github/workflows/sql-analysis.yml).
--
-- Note: keep ';' out of comments, the runner splits statements on it.

-- === SETUP: load the CSV and add derived columns ===
CREATE OR REPLACE VIEW reservations AS
SELECT * FROM read_csv_auto('python/Hotel Reservations.csv', header = true);

CREATE OR REPLACE VIEW base AS
SELECT
    r.*,
    no_of_weekend_nights + no_of_week_nights                         AS los,
    avg_price_per_room * (no_of_weekend_nights + no_of_week_nights)  AS booking_value,
    CASE WHEN booking_status = 'Canceled' THEN 1 ELSE 0 END          AS is_canceled,
    CASE
        WHEN lead_time <= 7   THEN '1) 0-7d'
        WHEN lead_time <= 30  THEN '2) 8-30d'
        WHEN lead_time <= 90  THEN '3) 31-90d'
        WHEN lead_time <= 180 THEN '4) 91-180d'
        ELSE                       '5) 180d+'
    END                                                              AS lead_bucket
FROM reservations r;

-- === DATASET ===
SELECT
    COUNT(*)          AS n_bookings,
    MIN(arrival_year) AS from_year,
    MAX(arrival_year) AS to_year
FROM base;

-- === HEADLINE KPIs ===
SELECT
    ROUND(AVG(is_canceled) * 100, 1)                                        AS cancellation_rate_pct,
    ROUND(AVG(avg_price_per_room), 2)                                       AS adr_all,
    ROUND(AVG(CASE WHEN is_canceled = 0 THEN avg_price_per_room END), 2)    AS adr_kept,
    ROUND(AVG(los), 2)                                                      AS avg_los,
    ROUND(AVG(lead_time), 1)                                                AS avg_lead_time,
    ROUND(AVG(repeated_guest) * 100, 1)                                     AS repeat_guest_share_pct
FROM base;

-- === REVENUE AND LEAKAGE (room-night value = ADR x length of stay) ===
SELECT
    ROUND(SUM(booking_value), 0)                                            AS potential_value,
    ROUND(SUM(CASE WHEN is_canceled = 0 THEN booking_value ELSE 0 END), 0)  AS realized_value,
    ROUND(SUM(CASE WHEN is_canceled = 1 THEN booking_value ELSE 0 END), 0)  AS lost_value,
    ROUND(SUM(CASE WHEN is_canceled = 1 THEN booking_value ELSE 0 END)
          * 100.0 / SUM(booking_value), 1)                                  AS lost_value_pct
FROM base;

-- === CANCELLATION BY MARKET SEGMENT (channel mix) ===
SELECT
    market_segment_type,
    COUNT(*)                                                                AS bookings,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 1)                      AS share_of_bookings_pct,
    ROUND(AVG(is_canceled) * 100, 1)                                        AS cxl_rate_pct,
    ROUND(AVG(avg_price_per_room), 2)                                       AS adr,
    ROUND(SUM(CASE WHEN is_canceled = 1 THEN booking_value ELSE 0 END), 0)  AS lost_value,
    ROUND(SUM(CASE WHEN is_canceled = 1 THEN booking_value ELSE 0 END) * 100.0
          / SUM(SUM(CASE WHEN is_canceled = 1 THEN booking_value ELSE 0 END)) OVER (), 1)
                                                                            AS share_of_lost_value_pct
FROM base
GROUP BY market_segment_type
ORDER BY bookings DESC;

-- === LEAD TIME vs CANCELLATION ===
SELECT
    lead_bucket,
    COUNT(*)                                AS bookings,
    ROUND(AVG(is_canceled) * 100, 1)        AS cxl_rate_pct,
    ROUND(AVG(avg_price_per_room), 2)       AS adr
FROM base
GROUP BY lead_bucket
ORDER BY lead_bucket;

-- === SPECIAL REQUESTS vs CANCELLATION ===
SELECT
    no_of_special_requests,
    COUNT(*)                                AS bookings,
    ROUND(AVG(is_canceled) * 100, 1)        AS cxl_rate_pct
FROM base
GROUP BY no_of_special_requests
ORDER BY no_of_special_requests;

-- === REPEAT GUESTS ===
SELECT
    repeated_guest,
    COUNT(*)                                AS bookings,
    ROUND(AVG(is_canceled) * 100, 1)        AS cxl_rate_pct,
    ROUND(AVG(avg_price_per_room), 2)       AS adr
FROM base
GROUP BY repeated_guest
ORDER BY repeated_guest;

-- === SEASONALITY (by arrival month, all years) ===
SELECT
    arrival_month,
    COUNT(*)                                                                AS bookings,
    ROUND(AVG(is_canceled) * 100, 1)                                        AS cxl_rate_pct,
    ROUND(AVG(avg_price_per_room), 1)                                       AS adr,
    ROUND(SUM(CASE WHEN is_canceled = 0 THEN booking_value ELSE 0 END), 0)  AS realized_revenue
FROM base
GROUP BY arrival_month
ORDER BY arrival_month;

-- === ROOM TYPE MIX ===
SELECT
    room_type_reserved,
    COUNT(*)                                AS bookings,
    ROUND(AVG(is_canceled) * 100, 1)        AS cxl_rate_pct,
    ROUND(AVG(avg_price_per_room), 2)       AS adr
FROM base
GROUP BY room_type_reserved
ORDER BY bookings DESC;
