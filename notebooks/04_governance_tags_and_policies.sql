-- Databricks notebook source
-- ============================================================
-- 04_governance_tags_and_policies.sql
-- Purpose:
--   - Create tags
--   - Apply tags to tables/columns
--   - Create policy-as-code (row filter + column masks)
--   - Demonstrate multi-attribute rules (role + department)
-- ============================================================

USE CATALOG dataminai;
CREATE SCHEMA IF NOT EXISTS dataminai.governance;

-- ---------- Tags ----------
CREATE TAG IF NOT EXISTS dataminai.governance.domain;
CREATE TAG IF NOT EXISTS dataminai.governance.sensitivity;

-- Table-level tag (student domain)
ALTER TABLE dataminai.gold.student_risk SET TAGS ('domain'='student');

-- Column tags for masking demo
-- (Wellbeing/disability columns exist in gold.student_risk as flags, and notes/details live in silver.* tables)
-- We'll tag Silver sensitive columns for masking examples:
ALTER TABLE dataminai.silver.wellbeing_clean
  ALTER COLUMN wellbeing_notes
  SET TAGS ('domain'='wellbeing','sensitivity'='high');

ALTER TABLE dataminai.silver.disability_clean
  ALTER COLUMN disability_type
  SET TAGS ('domain'='disability','sensitivity'='high');

ALTER TABLE dataminai.silver.disability_clean
  ALTER COLUMN adjustments
  SET TAGS ('domain'='disability','sensitivity'='high');

-- ---------- Helper functions (role + department) ----------
CREATE OR REPLACE FUNCTION dataminai.governance.user_role()
RETURN
  CASE
    WHEN is_member('role_admin')      THEN 'admin'
    WHEN is_member('role_disability') THEN 'disability'
    WHEN is_member('role_wellbeing')  THEN 'wellbeing'
    WHEN is_member('role_hod')        THEN 'hod'
    WHEN is_member('role_tutor')      THEN 'tutor'
    ELSE 'other'
  END;

CREATE OR REPLACE FUNCTION dataminai.governance.user_department()
RETURN
  CASE
    WHEN is_member('dept_cs') THEN 'CS'
    WHEN is_member('dept_ee') THEN 'EE'
    WHEN is_member('dept_me') THEN 'ME'
    ELSE NULL
  END;

-- ---------- Row filter: department + role ----------
CREATE OR REPLACE FUNCTION dataminai.governance.student_rls_multi(row_department STRING)
RETURN
  CASE
    WHEN dataminai.governance.user_role() IN ('admin', 'wellbeing', 'disability') THEN TRUE
    WHEN dataminai.governance.user_role() IN ('hod', 'tutor') THEN row_department = dataminai.governance.user_department()
    ELSE FALSE
  END;

ALTER TABLE dataminai.gold.student_risk
SET ROW FILTER dataminai.governance.student_rls_multi ON (department_code);

-- ---------- Column masks (domain + role) ----------
CREATE OR REPLACE FUNCTION dataminai.governance.mask_string_by_domain(val STRING, domain STRING)
RETURN
  CASE
    WHEN dataminai.governance.user_role() = 'admin' THEN val
    WHEN domain='wellbeing'  AND dataminai.governance.user_role() = 'wellbeing'  THEN val
    WHEN domain='disability' AND dataminai.governance.user_role() = 'disability' THEN val
    ELSE 'REDACTED'
  END;

-- Apply masks to Silver sensitive columns (notes/details)
ALTER TABLE dataminai.silver.wellbeing_clean
ALTER COLUMN wellbeing_notes
SET MASK dataminai.governance.mask_string_by_domain
USING COLUMNS ('wellbeing');

ALTER TABLE dataminai.silver.disability_clean
ALTER COLUMN disability_type
SET MASK dataminai.governance.mask_string_by_domain
USING COLUMNS ('disability');

ALTER TABLE dataminai.silver.disability_clean
ALTER COLUMN adjustments
SET MASK dataminai.governance.mask_string_by_domain
USING COLUMNS ('disability');

-- ---------- Test queries ----------
-- Tutors/HOD should be filtered to their dept in gold.student_risk:
SELECT department_code, count(*) AS n
FROM dataminai.gold.student_risk
GROUP BY department_code;

-- Sensitive columns masked unless in wellbeing/disability roles:
SELECT * FROM dataminai.silver.wellbeing_clean LIMIT 10;
SELECT * FROM dataminai.silver.disability_clean LIMIT 10;
