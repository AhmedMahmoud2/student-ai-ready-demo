# Databricks notebook source
# ============================================================
# 01_setup_and_load_uc.py
# Purpose:
#   - Create catalog/schemas/volumes (Unity Catalog)
#   - Copy CSVs from the Repo into a UC Volume
#   - Load Bronze tables as Delta in Unity Catalog
# ============================================================

import os
from pyspark.sql import functions as F

# ---- Parameters (edit as needed) ----
CATALOG = "dataminai"
BRONZE_SCHEMA = "bronze"
SILVER_SCHEMA = "silver"
GOLD_SCHEMA = "gold"
GOV_SCHEMA = "governance"

VOLUME_NAME = "demo_data"   # UC Volume inside bronze schema
DATA_SUBFOLDER = "csv"      # folder inside volume

# ---- Create schemas ----
spark.sql(f"CREATE CATALOG IF NOT EXISTS {CATALOG}")
for s in [BRONZE_SCHEMA, SILVER_SCHEMA, GOLD_SCHEMA, GOV_SCHEMA]:
    spark.sql(f"CREATE SCHEMA IF NOT EXISTS {CATALOG}.{s}")

# ---- Create a UC volume to store demo CSV files ----
spark.sql(f"CREATE VOLUME IF NOT EXISTS {CATALOG}.{BRONZE_SCHEMA}.{VOLUME_NAME}")

volume_path = f"/Volumes/{CATALOG}/{BRONZE_SCHEMA}/{VOLUME_NAME}/{DATA_SUBFOLDER}"
dbutils.fs.mkdirs(volume_path)

# ---- Locate repo 'data' folder (works when run from Databricks Repo) ----
# In Databricks Repos, your notebook path is under /Workspace/Repos/...
# We'll search upwards from current working directory to find a folder containing 'data/students_raw.csv'.
cwd = os.getcwd()
root = cwd
for _ in range(10):
    if os.path.exists(os.path.join(root, "data", "students_raw.csv")):
        break
    root = os.path.dirname(root)

data_dir = os.path.join(root, "data")
assert os.path.exists(os.path.join(data_dir, "students_raw.csv")), f"Could not find data folder from cwd={cwd}"

print("Repo data dir:", data_dir)
print("Target volume :", volume_path)

# ---- Copy CSVs into the UC volume ----
# dbutils.fs.cp supports file: -> dbfs:/Volumes/... in most workspaces.
# If your workspace blocks file: paths, use the alternative read/write approach below.
files = [
    "students_raw.csv",
    "tutor_raw.csv",
    "course_raw.csv",
    "faculty_raw.csv",
    "attendance_raw.csv",
    "assessments_raw.csv",
    "wellbeing_raw.csv",
    "disability_raw.csv",
    "metadata/ownership_registry.json"
]

for f in files:
    src = "file:" + os.path.join(data_dir, f)
    dst = volume_path + "/" + f
    # ensure nested folders exist
    if "/" in f:
        dbutils.fs.mkdirs(volume_path + "/" + os.path.dirname(f))
    print("Copy", src, "->", dst)
    dbutils.fs.cp(src, dst, True)

# ---- Helper to load CSV to UC Delta table ----
def load_csv_to_table(filename: str, table_fqn: str):
    path = f"{volume_path}/{filename}"
    df = (spark.read
            .option("header", True)
            .option("inferSchema", True)
            .csv(path))
    df.write.mode("overwrite").format("delta").saveAsTable(table_fqn)
    print("Loaded", table_fqn, "rows:", df.count())

# ---- Load Bronze tables ----
spark.sql(f"USE CATALOG {CATALOG}")
spark.sql(f"USE SCHEMA {BRONZE_SCHEMA}")

load_csv_to_table("faculty_raw.csv",     f"{CATALOG}.{BRONZE_SCHEMA}.faculty_raw")
load_csv_to_table("course_raw.csv",      f"{CATALOG}.{BRONZE_SCHEMA}.course_raw")
load_csv_to_table("tutor_raw.csv",       f"{CATALOG}.{BRONZE_SCHEMA}.tutor_raw")
load_csv_to_table("students_raw.csv",    f"{CATALOG}.{BRONZE_SCHEMA}.students_raw")
load_csv_to_table("attendance_raw.csv",  f"{CATALOG}.{BRONZE_SCHEMA}.attendance_raw")
load_csv_to_table("assessments_raw.csv", f"{CATALOG}.{BRONZE_SCHEMA}.assessments_raw")
load_csv_to_table("wellbeing_raw.csv",   f"{CATALOG}.{BRONZE_SCHEMA}.wellbeing_raw")
load_csv_to_table("disability_raw.csv",  f"{CATALOG}.{BRONZE_SCHEMA}.disability_raw")

display(spark.table(f"{CATALOG}.{BRONZE_SCHEMA}.students_raw").limit(10))
