terraform {
  # Bucket diisi saat init: terraform init -backend-config="bucket=NAMA_BUCKET"
  backend "gcs" {
    prefix = "terraform/state"
  }
}
