resource "google_storage_bucket" "landing" {
  name                        = "${var.project_id}-${var.name_prefix}-landing"
  location                    = var.region
  uniform_bucket_level_access = true
  versioning { enabled = true }

}