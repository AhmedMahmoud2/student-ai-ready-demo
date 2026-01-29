# student-ai-ready-demo (Databricks + Unity Catalog)

A tiny, opinionated demo repo for **AI-Ready** explanations in Databricks:
- ✅ CSV datasets (University/student domain)
- ✅ Bronze → Silver → Gold in Unity Catalog
- ✅ Intentional data quality issues + quarantine
- ✅ Tags + policy-as-code (Row Filter + Column Masking)
- ✅ Works with Catalog Explorer (Quality, Lineage, Policies, Permissions)

## Datasets
Located in `data/`:
- `students_raw.csv`
- `tutor_raw.csv`
- `course_raw.csv`
- `faculty_raw.csv`
- `attendance_raw.csv`
- `assessments_raw.csv`
- `wellbeing_raw.csv`
- `disability_raw.csv`
- `metadata/ownership_registry.json` (example ownership registry)

### Intentional quality issues
- Duplicate or missing student_id, missing email, invalid department codes
- Orphan course/faculty references and negative credits
- Attendance with invalid dates, negative minutes, unknown student/course
- Assessments with score > max_score, missing keys/dates
- Sensitive tables with missing student_id / unknown student_id

## What you’ll build (Unity Catalog)
**Bronze**
- `dataminai.bronze.*` raw tables loaded from CSV

**Silver**
- `dataminai.silver.*` cleaned tables
- `dataminai.governance.*_quarantine` quarantined bad records

**Gold**
- `dataminai.gold.student_features`
- `dataminai.gold.student_risk` (explainable demo risk score)

## Notebooks (run in order)
1. `notebooks/01_setup_and_load_uc.py`
   - Creates catalog/schemas/volume
   - Copies CSVs into a UC Volume
   - Loads Bronze Delta tables into Unity Catalog

2. `notebooks/02_silver_clean_and_quarantine.sql`
   - Cleans Bronze → Silver
   - Writes quarantine tables for bad records (audit evidence of validation)

3. `notebooks/03_gold_features_and_risk.sql`
   - Builds Gold features + risk score (AI-ready curated dataset)

4. `notebooks/04_governance_tags_and_policies.sql`
   - Creates tags
   - Applies tags (domain/sensitivity)
   - Applies **policy-as-code**:
     - Row-level filter: department + role
     - Column masking: wellbeing/disability details

## Demo governance groups (create in your tenant)
This repo assumes these groups exist (rename in notebook if needed):

**Role groups**
- `role_tutor`
- `role_hod`
- `role_wellbeing`
- `role_disability`
- `role_admin`

**Department groups**
- `dept_cs`
- `dept_ee`
- `dept_me`

Then add your test users to combinations like:
- Tutor CS: `role_tutor` + `dept_cs`
- HoD EE: `role_hod` + `dept_ee`
- Wellbeing: `role_wellbeing`
- Disability: `role_disability`
- Admin: `role_admin`

## How to use this for AI-Ready assessment
Use Catalog Explorer to show:
- **Quality tab**: profiling + monitoring (Bronze vs Silver)
- **Lineage tab**: transformations Bronze→Silver→Gold
- **Policies**: row filters + masks changing results without changing SQL
- **Audit** (if enabled): evidence of access decisions

This is your “Before you build AI, build the environment” story in a runnable dataset.

---
Created for Ahmed Mahmoud / DataMindAI demos.
