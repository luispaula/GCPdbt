import os, io, uuid, datetime as dt
from typing import Optional, Iterable

import pandas as pd
import pyarrow as pa
import pyarrow.parquet as pq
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

df = pd.read_csv('/Users/du/Downloads/Data Engineer_case study/PupilAttendance.csv')

#print(df.head())

for c in df.columns:
        df[c] = df[c].astype(str)
        df["_ingest_ts"]   = pd.Timestamp.utcnow()
        
#print(df.head())

date_col = next((c for c in DATE_CANDIDATES if c in df.columns), None)

print(date_col)
df["__dt_candidate"] = df[date_col].apply(to_iso_date)

#print(df.head())
valid = df[df["__dt_candidate"].notna()].copy()
invalid = df[df["__dt_candidate"].isna()].copy()
        

#print(valid.head())
#print(invalid.head())

for dval, part in valid.groupby("__dt_candidate"):
        part = part.copy()
        part["snapshot_date"] = part["__dt_candidate"]
        part["dt"] = dval
        part.drop(columns=["__dt_candidate"])
        print(part.head())
        break