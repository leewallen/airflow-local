WITH ordered AS (
  SELECT
    light_id,
    light_name,
    observation_time,
    "on",
    LEAD(observation_time) OVER (
      PARTITION BY light_id
      ORDER BY observation_time
    ) AS next_time
  FROM hue_state_observations
),

on_intervals AS (
  SELECT
    light_id,
    light_name,
    observation_time AS start_time,
    COALESCE(next_time, now()) AS end_time
  FROM ordered
  WHERE "on" = TRUE
    AND (next_time IS NULL OR next_time > observation_time)
),

split_by_day AS (
  SELECT
    oi.light_id,
    oi.light_name,
    gs.day AS day_start,
    GREATEST(oi.start_time, gs.day) AS interval_start,
    LEAST(oi.end_time, gs.day + INTERVAL '1 day') AS interval_end
  FROM on_intervals oi
  CROSS JOIN generate_series(
    date_trunc('day', oi.start_time),
    date_trunc('day', oi.end_time),
    INTERVAL '1 day'
  ) AS gs(day)
),

durations AS (
  SELECT
    light_id,
    light_name,
    day_start::DATE AS day,
    EXTRACT(EPOCH FROM (interval_end - interval_start)) AS on_seconds
  FROM split_by_day
  WHERE interval_end > interval_start
)

SELECT
  light_id,
  any_value(light_name) AS light_name,
  day,
  SUM(on_seconds) AS on_seconds,
  (CAST(ROUND(SUM(on_seconds)) AS BIGINT)) * INTERVAL '1 second' AS on_duration
FROM durations
GROUP BY light_id, day
ORDER BY
  (CAST(ROUND(SUM(on_seconds)) AS BIGINT)) DESC;