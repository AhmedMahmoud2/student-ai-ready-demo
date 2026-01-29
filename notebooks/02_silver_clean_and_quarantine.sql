-- Databricks notebook source
-- ============================================================
-- 02_silver_clean_and_quarantine.sql
-- Purpose:
--   - Clean Bronze -> Silver
--   - Quarantine bad records (intentional quality issues)
--   - Create Silver conformed tables
-- ============================================================

USE CATALOG dataminai;

-- Quarantine schema/tables (Silver or Governance)
CREATE SCHEMA IF NOT EXISTS dataminai.governance;

-- 1) Students: quarantine bad IDs / bad dept / bad DOB / duplicates
CREATE OR REPLACE TABLE dataminai.governance.students_quarantine AS
SELECT *
FROM dataminai.bronze.students_raw
WHERE student_id IS NULL
   OR student_id = ''
   OR department_code NOT IN ('CS','EE','ME')
   OR date_of_birth RLIKE '.*[a-zA-Z].*'
   OR email IS NULL OR email = '';

-- Keep latest record per student_id (dedupe), and enforce basic validity
CREATE OR REPLACE TABLE dataminai.silver.students_clean AS
WITH base AS (
  SELECT *
  FROM dataminai.bronze.students_raw
  WHERE student_id IS NOT NULL AND student_id <> ''
),
dedup AS (
  SELECT *, row_number() OVER (PARTITION BY student_id ORDER BY entry_year DESC) AS rn
  FROM base
)
SELECT
  student_id,
  initcap(first_name) AS first_name,
  initcap(last_name)  AS last_name,
  lower(email)        AS email,
  department_code,
  CAST(entry_year AS INT) AS entry_year,
  CAST(date_of_birth AS DATE) AS date_of_birth,
  home_postcode,
  international_flag,
  status
FROM dedup
WHERE rn = 1
  AND department_code IN ('CS','EE','ME')
  AND email IS NOT NULL AND email <> ''
  AND CAST(date_of_birth AS DATE) IS NOT NULL;

-- 2) Courses: quarantine invalid credits / unknown faculty
CREATE OR REPLACE TABLE dataminai.governance.course_quarantine AS
SELECT *
FROM dataminai.bronze.course_raw
WHERE credits < 0
   OR department_code NOT IN ('CS','EE','ME')
   OR faculty_id NOT IN (SELECT faculty_id FROM dataminai.bronze.faculty_raw);

CREATE OR REPLACE TABLE dataminai.silver.course_clean AS
SELECT *
FROM dataminai.bronze.course_raw
WHERE credits >= 0
  AND department_code IN ('CS','EE','ME')
  AND faculty_id IN (SELECT faculty_id FROM dataminai.bronze.faculty_raw);

-- 3) Attendance: quarantine invalid minutes / invalid student/course/date
CREATE OR REPLACE TABLE dataminai.governance.attendance_quarantine AS
SELECT *
FROM dataminai.bronze.attendance_raw
WHERE minutes_attended < 0
   OR student_id NOT IN (SELECT student_id FROM dataminai.silver.students_clean)
   OR course_id  NOT IN (SELECT course_id  FROM dataminai.silver.course_clean)
   OR TRY_CAST(session_date AS DATE) IS NULL;

CREATE OR REPLACE TABLE dataminai.silver.attendance_clean AS
SELECT
  attendance_id,
  student_id,
  course_id,
  CAST(session_date AS DATE) AS session_date,
  present_flag,
  CAST(minutes_attended AS INT) AS minutes_attended
FROM dataminai.bronze.attendance_raw
WHERE minutes_attended >= 0
  AND student_id IN (SELECT student_id FROM dataminai.silver.students_clean)
  AND course_id  IN (SELECT course_id  FROM dataminai.silver.course_clean)
  AND TRY_CAST(session_date AS DATE) IS NOT NULL;

-- 4) Assessments: quarantine score > max_score, missing keys
CREATE OR REPLACE TABLE dataminai.governance.assessments_quarantine AS
SELECT *
FROM dataminai.bronze.assessments_raw
WHERE student_id IS NULL OR student_id = ''
   OR course_id  IS NULL OR course_id  = ''
   OR score IS NULL
   OR score > max_score
   OR TRY_CAST(assessment_date AS DATE) IS NULL;

CREATE OR REPLACE TABLE dataminai.silver.assessments_clean AS
SELECT
  assessment_id,
  student_id,
  course_id,
  CAST(assessment_date AS DATE) AS assessment_date,
  CAST(score AS DOUBLE) AS score,
  CAST(max_score AS DOUBLE) AS max_score,
  assessment_type
FROM dataminai.bronze.assessments_raw
WHERE student_id IN (SELECT student_id FROM dataminai.silver.students_clean)
  AND course_id  IN (SELECT course_id  FROM dataminai.silver.course_clean)
  AND score IS NOT NULL
  AND score <= max_score
  AND TRY_CAST(assessment_date AS DATE) IS NOT NULL;

-- 5) Wellbeing/Disability: clean sensitive tables (keep for masking demo)
CREATE OR REPLACE TABLE dataminai.silver.wellbeing_clean AS
SELECT
  student_id,
  wellbeing_flag,
  wellbeing_notes,
  CAST(last_updated AS DATE) AS last_updated
FROM dataminai.bronze.wellbeing_raw
WHERE student_id IN (SELECT student_id FROM dataminai.silver.students_clean)
  AND TRY_CAST(last_updated AS DATE) IS NOT NULL;

CREATE OR REPLACE TABLE dataminai.silver.disability_clean AS
SELECT
  student_id,
  disability_flag,
  disability_type,
  adjustments,
  CAST(last_updated AS DATE) AS last_updated
FROM dataminai.bronze.disability_raw
WHERE student_id IN (SELECT student_id FROM dataminai.silver.students_clean)
  AND TRY_CAST(last_updated AS DATE) IS NOT NULL;

-- Quick checks
SELECT 'students_clean' AS tbl, count(*) AS rows FROM dataminai.silver.students_clean
UNION ALL SELECT 'students_quarantine', count(*) FROM dataminai.governance.students_quarantine
UNION ALL SELECT 'attendance_clean', count(*) FROM dataminai.silver.attendance_clean
UNION ALL SELECT 'attendance_quarantine', count(*) FROM dataminai.governance.attendance_quarantine;
