output "service_account_email" { value = google_service_account.etl.email }
output "landing_bucket" { value = google_storage_bucket.landing.name }
output "datasets" {
  value = { raw = google_bigquery_dataset.raw.dataset_id, stg = google_bigquery_dataset.stg.dataset_id, dm = google_bigquery_dataset.dm.dataset_id, ops = google_bigquery_dataset.ops.dataset_id }
}
