#!/usr/bin/env python3
"""
Bronze loader (CSV -> Parquet) with idempotency + partitioning.
- Reads:  gs://<bucket>/<feed>/dt=<RUN_DATE>/*.csv   (landing)
- Writes: gs://<bucket>/bronze/<feed>/dt=<BUSINESS_DATE>/batch_id=<uuid>/*.parquet
- Splits by business date (SnapshotDate/Date/TransactionDate/TxDate). Fallback: ingest date.
- Skips already-processed objects using BigQuery ops.file_registry.
- Optional: (re)create external tables raw.<feed>_parquet_ext.
"""

import os, io, uuid, datetime as dt
from typing import Optional, Iterable

import pandas as pd
import pyarrow as pa
import pyarrow.parquet as pq
from google.cloud import storage, bigquery

PROJECT   = os.environ["GCP_PROJECT_ID"]
BUCKET    = os.environ["LANDING_BUCKET"]
RUN_DATE  = os.environ.get("RUN_DATE") or dt.date.today().isoformat()
BRONZE    = os.environ.get("BRONZE_PREFIX", "bronze")
BQ_LOC    = os.environ.get("BQ_LOCATION", "EU")
CREATE_ET = os.environ.get("CREATE_EXTERNAL_TABLES", "false").lower() == "true"
FEEDS     = [f.strip() for f in os.environ.get("FEEDS", "pupils,attendance").split(",") if f.strip()]

DATE_CANDIDATES = ["SnapshotDate", "Date"]

def to_iso_date(val: str) -> Optional[str]:
    s = str(val).strip()
    if not s or s.lower() in {"nan","none","null"}:
        return None
    for fmt in ("%Y-%m-%d","%Y/%m/%d","%d/%m/%Y","%m/%d/%Y"):
        try:
            return dt.datetime.strptime(s, fmt).date().isoformat()
        except Exception:
            continue
    return None

def bq() -> bigquery.Client:
    return bigquery.Client(project=PROJECT, location=BQ_LOC)

def ensure_registry():
    sql = f"""
    CREATE SCHEMA IF NOT EXISTS `{PROJECT}.ops`;
    CREATE TABLE IF NOT EXISTS `{PROJECT}.ops.file_registry` (
      gcs_uri STRING NOT NULL,
      feed STRING NOT NULL,
      run_date DATE NOT NULL,
      md5 STRING,
      size INT64,
      processed_at TIMESTAMP NOT NULL
    ) PARTITION BY run_date;
    """
    bq().query(sql).result()

def already_processed(uris: Iterable[str], run_date: str, feed: str) -> set[str]:
    if not uris:
        return set()
    literals = ",".join([f"'{u}'" for u in uris])
    sql = f"""
    SELECT gcs_uri
    FROM `{PROJECT}.ops.file_registry`
    WHERE run_date = DATE('{run_date}') AND feed = @feed AND gcs_uri IN ({literals})
    """
    job = bq().query(sql, job_config=bigquery.QueryJobConfig(
        query_parameters=[bigquery.ScalarQueryParameter("feed","STRING",feed)]
    ))
    return {row["gcs_uri"] for row in job.result()}

def log_processed(uri: str, feed: str, run_date: str, md5: Optional[str], size: int):
    sql = f"""
    INSERT INTO `{PROJECT}.ops.file_registry` (gcs_uri, feed, run_date, md5, size, processed_at)
    VALUES (@uri, @feed, DATE(@run_date), @md5, @size, CURRENT_TIMESTAMP())
    """
    cfg = bigquery.QueryJobConfig(query_parameters=[
        bigquery.ScalarQueryParameter("uri","STRING",uri),
        bigquery.ScalarQueryParameter("feed","STRING",feed),
        bigquery.ScalarQueryParameter("run_date","STRING",run_date),
        bigquery.ScalarQueryParameter("md5","STRING",md5 or None),
        bigquery.ScalarQueryParameter("size","INT64",size or 0),
    ])
    bq().query(sql, job_config=cfg).result()

def write_parquet(df: pd.DataFrame, bucket: storage.Bucket, dest: str):
    table = pa.Table.from_pandas(df, preserve_index=False)
    buf = io.BytesIO()
    pq.write_table(table, buf, compression="snappy")
    bucket.blob(dest).upload_from_string(buf.getvalue(), content_type="application/octet-stream")
    print(f"[OK] wrote gs://{bucket.name}/{dest}  ({len(buf.getvalue())/1024**2:.2f} MB)")

def create_external_table(feed: str):
    sql = f"""
    CREATE OR REPLACE EXTERNAL TABLE `{PROJECT}.raw.{feed}_parquet_ext`
    WITH PARTITION COLUMNS (dt DATE)
    OPTIONS (
      format = 'PARQUET',
      uris = ['gs://{BUCKET}/{BRONZE}/{feed}/*'],
      hive_partition_uri_prefix = 'gs://{BUCKET}/{BRONZE}/{feed}/'
    );
    """
    bq().query(sql).result()
    print(f"[OK] external table updated: {PROJECT}.raw.{feed}_parquet_ext")
    
def archive_blob(bucket: storage.Bucket, blob: storage.Blob, run_date: str, feed: str):
    """Move (copy+delete) the processed landing CSV to processed/dt=.../"""
    archive_prefix = os.environ.get("ARCHIVE_PREFIX", "processed")
    dest_name = f"{feed}/{archive_prefix}/dt={run_date}/{os.path.basename(blob.name)}"
    dest_blob = bucket.blob(dest_name)
    # copy then delete
    bucket.copy_blob(blob, bucket, new_name=dest_name)
    blob.delete()
    print(f"[ARCHIVE] moved gs://{bucket.name}/{blob.name} -> gs://{bucket.name}/{dest_name}")

def process_feed(feed: str):
    storage_client = storage.Client(project=PROJECT)
    bucket = storage_client.bucket(BUCKET)
    batch_id = str(uuid.uuid4())

    prefix = f"{feed}/dt={RUN_DATE}/"
    blobs = [b for b in storage_client.list_blobs(bucket, prefix=prefix) if b.name.lower().endswith(".csv")]
    if not blobs:
        print(f"[WARN] no CSVs in gs://{BUCKET}/{prefix}")
        return

    uris = [f"gs://{BUCKET}/{b.name}" for b in blobs]
    ensure_registry()
    done = already_processed(uris, RUN_DATE, feed)
    todo = [(b,u) for b,u in zip(blobs,uris) if u not in done]

    if done:
        print(f"[INFO] skipping {len(done)} already processed for feed={feed}, dt={RUN_DATE}")
    if not todo:
        print(f"[INFO] nothing to process for feed={feed}, dt={RUN_DATE}")
        return

    for blob, uri in todo:
        print(f"[READ] {uri}")
        df = pd.read_csv(io.BytesIO(blob.download_as_bytes()))
        for c in df.columns:
            df[c] = df[c].astype(str)
        df["_ingest_ts"]   = pd.Timestamp.utcnow()
        df["_source_file"] = uri
        df["_batch_id"]    = batch_id

        date_col = next((c for c in DATE_CANDIDATES if c in df.columns), None)
        if date_col:
            df["__dt_candidate"] = df[date_col].apply(to_iso_date)
            valid = df[df["__dt_candidate"].notna()].copy()
            invalid = df[df["__dt_candidate"].isna()].copy()

            for dval, part in valid.groupby("__dt_candidate"):
                part = part.copy()
                #part["snapshot_date"] = part["__dt_candidate"]
                part["dt"] = dval
                part = part.drop(columns=["__dt_candidate"])
                base = os.path.basename(blob.name).rsplit(".", 1)[0]
                fname = f"{base}__{batch_id}.parquet"
                dest  = f"{BRONZE}/{feed}/dt={dval}/{fname}"
                write_parquet(part, bucket, dest)

            if len(invalid):
                ingest_dt = dt.date.today().isoformat()
                invalid = invalid.copy()
                #invalid["snapshot_date"] = None
                invalid = invalid.drop(columns=["__dt_candidate"])
                invalid["dt"] = ingest_dt
                base = os.path.basename(blob.name).rsplit(".", 1)[0]
                fname = f"{base}__{batch_id}.parquet"
                dest  = f"{BRONZE}/{feed}/dt={dval}/{fname}"
                write_parquet(part, bucket, dest)
        else:
            ingest_dt = dt.date.today().isoformat()
            #df["snapshot_date"] = None
            df["dt"] = ingest_dt
            df = df.drop(columns=["__dt_candidate"])
            base = os.path.basename(blob.name).rsplit(".", 1)[0]
            fname = f"{base}__{batch_id}.parquet"
            dest  = f"{BRONZE}/{feed}/dt={dval}/{fname}"
            write_parquet(part, bucket, dest)

        try:
            log_processed(uri=uri, feed=feed, run_date=RUN_DATE, md5=blob.md5_hash, size=blob.size or 0)
        except Exception as e:
            print(f"[WARN] failed to log registry for {uri}: {e}")
        
        if os.environ.get("MOVE_PROCESSED", "false").lower() == "true":
            try:
                archive_blob(bucket, blob, RUN_DATE, feed)
            except Exception as e:
                print(f"[WARN] failed to archive {uri}: {e}")

def main():
    for feed in FEEDS:
        process_feed(feed)
    if CREATE_ET:
        for feed in FEEDS:
            create_external_table(feed)

if __name__ == "__main__":
    main()
