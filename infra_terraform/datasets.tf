resource "google_bigquery_dataset" "raw" {
  dataset_id  = "raw"
  location    = var.location
  description = "External/bronze"
}
resource "google_bigquery_dataset" "stg" {
  dataset_id  = "stg"
  location    = var.location
  description = "Staging"
}
resource "google_bigquery_dataset" "dm" {
  dataset_id  = "dm"
  location    = var.location
  description = "Data mart"
}
resource "google_bigquery_dataset" "ops" {
  dataset_id  = "ops"
  location    = var.location
  description = "Ops"
}
