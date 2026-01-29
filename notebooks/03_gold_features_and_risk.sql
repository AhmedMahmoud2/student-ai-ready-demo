-- Databricks notebook source
-- ============================================================
-- 03_gold_features_and_risk.sql
-- Purpose:
--   - Build Gold 'student_risk' table from Silver
--   - Create explainable features used for AI / analytics
-- ============================================================

USE CATALOG dataminai;

CREATE OR REPLACE TABLE dataminai.gold.student_features AS
WITH att AS (
  SELECT student_id,
         avg(minutes_attended) AS avg_minutes_attended,
         sum(CASE WHEN present_flag='N' THEN 1 ELSE 0 END) AS absences
  FROM dataminai.silver.attendance_clean
  GROUP BY student_id
),
ass AS (
  SELECT student_id,
         avg(score / max_score) AS avg_score_pct,
         sum(CASE WHEN assessment_type='summative' THEN 1 ELSE 0 END) AS summative_count
  FROM dataminai.silver.assessments_clean
  GROUP BY student_id
),
wb AS (
  SELECT student_id,
         max(CASE WHEN wellbeing_flag='Y' THEN 1 ELSE 0 END) AS wellbeing_flag
  FROM dataminai.silver.wellbeing_clean
  GROUP BY student_id
),
dis AS (
  SELECT student_id,
         max(CASE WHEN disability_flag='Y' THEN 1 ELSE 0 END) AS disability_flag
  FROM dataminai.silver.disability_clean
  GROUP BY student_id
)
SELECT
  s.student_id,
  s.department_code,
  s.entry_year,
  coalesce(att.avg_minutes_attended, 0.0) AS avg_minutes_attended,
  coalesce(att.absences, 0)              AS absences,
  coalesce(ass.avg_score_pct, 0.0)       AS avg_score_pct,
  coalesce(ass.summative_count, 0)       AS summative_count,
  coalesce(wb.wellbeing_flag, 0)         AS wellbeing_flag,
  coalesce(dis.disability_flag, 0)       AS disability_flag
FROM dataminai.silver.students_clean s
LEFT JOIN att ON s.student_id = att.student_id
LEFT JOIN ass ON s.student_id = ass.student_id
LEFT JOIN wb  ON s.student_id = wb.student_id
LEFT JOIN dis ON s.student_id = dis.student_id;

-- Simple, explainable 'risk_score' (demo only)
CREATE OR REPLACE TABLE dataminai.gold.student_risk AS
SELECT
  f.*,
  CAST(
    least(
      1.0,
      greatest(
        0.0,
        (0.6 * (1 - avg_score_pct)) +
        (0.3 * (absences / 10.0)) +
        (0.1 * (CASE WHEN wellbeing_flag=1 THEN 1 ELSE 0 END))
      )
    ) AS DOUBLE
  ) AS risk_score,
  CASE
    WHEN risk_score >= 0.75 THEN 'HIGH'
    WHEN risk_score >= 0.45 THEN 'MEDIUM'
    ELSE 'LOW'
  END AS risk_band
FROM dataminai.gold.student_features f;

SELECT risk_band, count(*) AS n
FROM dataminai.gold.student_risk
GROUP BY risk_band
ORDER BY n DESC;
