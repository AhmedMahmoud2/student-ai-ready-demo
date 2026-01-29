# Databricks notebook source
# MAGIC %md
# MAGIC # AI-Ready Demo Driver (End-to-End)
# MAGIC
# MAGIC This notebook runs the **entire repo** end-to-end and then tells you **exactly what to click in Catalog Explorer**
# MAGIC so you can record a clean YouTube walkthrough.
# MAGIC
# MAGIC **Run order**
# MAGIC 1. Create UC objects + load CSVs → **Bronze**
# MAGIC 2. Clean + quarantine → **Silver**
# MAGIC 3. Feature engineering + risk scoring → **Gold**
# MAGIC 4. Tags + ABAC policies (Row filter + Column masks) → **Governance**
# MAGIC
# MAGIC ---
# MAGIC ## Before you run
# MAGIC Create (or map) these groups in your Databricks environment for the demo:
# MAGIC
# MAGIC **Role groups**
# MAGIC - `role_tutor`, `role_hod`, `role_wellbeing`, `role_disability`, `role_admin`
# MAGIC
# MAGIC **Department groups**
# MAGIC - `dept_cs`, `dept_ee`, `dept_me`
# MAGIC
# MAGIC Example demo user memberships:
# MAGIC - Tutor CS: `role_tutor` + `dept_cs`
# MAGIC - Wellbeing: `role_wellbeing`
# MAGIC - Disability: `role_disability`
# MAGIC - Admin: `role_admin`
# MAGIC
# MAGIC > If you don’t want to create groups yet, you can still run the pipeline end-to-end.
# MAGIC > Policies will be created, but access behaviour depends on membership.
# MAGIC
# MAGIC ---

# COMMAND ----------

print("✅ Starting AI-Ready end-to-end demo run...")
print("Repo notebooks will create UC tables under: dataminai.{bronze|silver|gold|governance}")

# COMMAND ----------

# MAGIC %md
# MAGIC ## 1) Load CSVs into Unity Catalog (Bronze)
# MAGIC This creates:
# MAGIC - Catalog: `dataminai`
# MAGIC - Schemas: `bronze`, `silver`, `gold`, `governance`
# MAGIC - Volume: `dataminai.bronze.demo_data`
# MAGIC - Bronze Delta tables (students_raw, tutor_raw, course_raw, faculty_raw, attendance_raw, assessments_raw, wellbeing_raw, disability_raw)

# COMMAND ----------
# MAGIC %run ./01_setup_and_load_uc

# COMMAND ----------

# MAGIC %md
# MAGIC ## 2) Silver clean + quarantine
# MAGIC This creates Silver tables and quarantine tables that intentionally capture bad records (AI-Ready **Trust** evidence).

# COMMAND ----------
# MAGIC %run ./02_silver_clean_and_quarantine

# COMMAND ----------

# MAGIC %md
# MAGIC ## 3) Gold features + risk scoring
# MAGIC This creates a simple feature set and a `student_risk` gold table for policy + masking demos.

# COMMAND ----------
# MAGIC %run ./03_gold_features_and_risk

# COMMAND ----------

# MAGIC %md
# MAGIC ## 4) Governance: Tags + Policies (ABAC)
# MAGIC Applies:
# MAGIC - Table/column tags (domain + sensitivity)
# MAGIC - Row filter: **department + role** (multi-attribute RLS)
# MAGIC - Column masks: wellbeing/disability fields

# COMMAND ----------
# MAGIC %run ./04_governance_tags_and_policies

# COMMAND ----------

# MAGIC %md
# MAGIC # ✅ What to click in Catalog Explorer (YouTube walkthrough script)
# MAGIC
# MAGIC Use this as your on-screen checklist.
# MAGIC
# MAGIC ---
# MAGIC ## A) Prove the Medallion structure exists
# MAGIC 1. **Catalog Explorer** → open catalog **`dataminai`**
# MAGIC 2. Click schema **`bronze`**
# MAGIC 3. Open table **`students_raw`**
# MAGIC    - Click **Sample Data** (show raw columns)
# MAGIC    - Click **Quality** → show Profiling panel / dashboard link
# MAGIC 4. Go back and open schema **`silver`**
# MAGIC 5. Open table **`students_clean`**
# MAGIC    - Show that nulls/invalids are reduced (Sample Data)
# MAGIC    - **Quality** tab again (profiling exists here too)
# MAGIC 6. Go to schema **`gold`**
# MAGIC 7. Open table **`student_risk`**
# MAGIC    - This is what your AI or analytics model consumes
# MAGIC
# MAGIC ---
# MAGIC ## B) Show “Trust” evidence (quality + quarantine)
# MAGIC 1. In schema **`silver`**, find quarantine tables (e.g. `students_quarantine`, `attendance_quarantine`)
# MAGIC 2. Open them and show:
# MAGIC    - Bad records are retained for investigation (not silently dropped)
# MAGIC 3. Back on `students_clean`, mention:
# MAGIC    - profiling shows stability improving from Bronze→Silver
# MAGIC
# MAGIC ---
# MAGIC ## C) Show “Control” evidence (Policies: Row + Column)
# MAGIC 1. In `dataminai` catalog → click **Policies**
# MAGIC 2. Explain:
# MAGIC    - Row filter policy enforces department access
# MAGIC    - Masking policy protects wellbeing/disability fields
# MAGIC 3. Open table **`gold.student_risk`** → click **Policies**
# MAGIC    - Show attached filters/masks (if shown in your UI)
# MAGIC
# MAGIC ---
# MAGIC ## D) Run the same query as different users (the money demo)
# MAGIC Use the SQL below in a SQL Editor / Notebook cell.
# MAGIC
# MAGIC **Query**
# MAGIC ```sql
# MAGIC SELECT
# MAGIC   student_id,
# MAGIC   department_code,
# MAGIC   attendance_rate,
# MAGIC   avg_mark,
# MAGIC   risk_score,
# MAGIC   wellbeing_notes,
# MAGIC   disability_flag,
# MAGIC   disability_details
# MAGIC FROM dataminai.gold.student_risk
# MAGIC ORDER BY risk_score DESC
# MAGIC LIMIT 20;
# MAGIC ```
# MAGIC
# MAGIC **Expected behaviour**
# MAGIC - Tutor (CS): sees **only CS rows**, wellbeing/disability columns **masked**
# MAGIC - Wellbeing team: sees **all departments**, wellbeing columns **unmasked**, disability **masked**
# MAGIC - Disability team: sees **all departments**, disability **unmasked**, wellbeing **masked**
# MAGIC - Admin: sees **all rows + all columns**
# MAGIC
# MAGIC ---
# MAGIC ## E) Show “Audit” evidence
# MAGIC 1. In a notebook, query audit logs (if enabled in your workspace):
# MAGIC ```sql
# MAGIC SELECT event_time, user_identity.email, action_name, object_name
# MAGIC FROM system.access.audit
# MAGIC WHERE object_name LIKE '%student_risk%'
# MAGIC ORDER BY event_time DESC
# MAGIC LIMIT 50;
# MAGIC ```
# MAGIC 2. Explain:
# MAGIC    - “We can prove who accessed what, when”
# MAGIC
# MAGIC ---
# MAGIC ## F) Show Lineage
# MAGIC 1. Open `gold.student_risk`
# MAGIC 2. Click **Lineage**
# MAGIC 3. Point to upstream tables: Bronze → Silver → Gold
# MAGIC
# MAGIC ---
# MAGIC ## G) Close with AI-Ready assessment summary
# MAGIC - **Trust:** profiling + quarantine + clean silver
# MAGIC - **Control:** ABAC row filter + column masking
# MAGIC - **Context:** lineage across medallion layers
# MAGIC - **Feedback:** enable anomaly detection after baseline (optional next step)
# MAGIC
# MAGIC ---
