resource "google_service_account" "etl" {
  account_id   = "${var.name_prefix}-etl"
  display_name = "ETL / dbt runner"
}
resource "google_project_iam_member" "bq_jobuser" {
  project = var.project_id
  role    = "roles/bigquery.jobUser"
  member  = "serviceAccount:${google_service_account.etl.email}"
}
resource "google_bigquery_dataset_iam_member" "stg_edit" {
  dataset_id = google_bigquery_dataset.stg.dataset_id
  role       = "roles/bigquery.dataEditor"
  member     = "serviceAccount:${google_service_account.etl.email}"
}
resource "google_bigquery_dataset_iam_member" "dm_edit" {
  dataset_id = google_bigquery_dataset.dm.dataset_id
  role       = "roles/bigquery.dataEditor"
  member     = "serviceAccount:${google_service_account.etl.email}"
}
resource "google_bigquery_dataset_iam_member" "ops_edit" {
  dataset_id = google_bigquery_dataset.ops.dataset_id
  role       = "roles/bigquery.dataEditor"
  member     = "serviceAccount:${google_service_account.etl.email}"
}
resource "google_storage_bucket_iam_member" "landing_read" {
  bucket = google_storage_bucket.landing.name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${google_service_account.etl.email}"
}
resource "google_bigquery_dataset_iam_member" "raw_view" {
  dataset_id = google_bigquery_dataset.raw.dataset_id
  role       = "roles/bigquery.dataViewer"
  member     = "serviceAccount:${google_service_account.etl.email}"
}
# Give dbt SA the ability to call datasets.create (dbt's "ensure schema" step)
resource "google_project_iam_member" "bq_user" {
  project = var.project_id
  role    = "roles/bigquery.user"
  member  = "serviceAccount:${google_service_account.etl.email}"
}
