# Testing dan Verifikasi

Contoh di bawah memakai nilai bawaan (`indra`, `dev`, `web-server`). Ganti sesuai variabel Anda.

## 1. Sebelum apply

```bash
make validate
```

```bash
cd infrastructure && terraform test
```

`terraform test` memakai provider tiruan. Lolos test belum menjamin `apply` berhasil: aturan WAF,
kuota, dan izin IAM baru diperiksa oleh GCP saat apply.

Periksa `terraform plan` sebelum apply (lihat [README](../README.md#cara-pakai)).

## 2. Setelah apply

Jalankan dari folder `infrastructure`.

```bash
terraform output
```

### Jaringan

- [ ] VPC `indra-dev-web-server-vpc`, subnet dengan Private Google Access aktif
- [ ] Cloud NAT `indra-dev-web-server-nat` ada
- [ ] Firewall `...-fw-allow-ssh-iap`: port 22 hanya dari `35.235.240.0/20`
- [ ] Firewall `...-fw-allow-http`: port 80 hanya dari `130.211.0.0/22` dan `35.191.0.0/16`

### Compute

- [ ] MIG `indra-dev-web-server-mig` berisi `instance_count` VM
- [ ] VM tidak punya External IP

```bash
gcloud compute instance-groups managed list-instances indra-dev-web-server-mig --zone=asia-southeast2-a --project=PROJECT_ID
```

### Load balancer

- [ ] Backend berstatus `HEALTHY`

```bash
gcloud compute backend-services get-health indra-dev-web-server-lb-backend-service --global --project=PROJECT_ID
```

- [ ] A record domain mengarah ke `load_balancer_ip`
- [ ] Sertifikat berstatus `ACTIVE`

```bash
gcloud compute ssl-certificates list --project=PROJECT_ID
```

- [ ] `http://DOMAIN` dialihkan (301) ke `https://DOMAIN`
- [ ] `https://DOMAIN` menampilkan `Hello from Terraform Managed Instance Group!` diikuti hostname

```bash
curl -I http://DOMAIN
```

```bash
curl https://DOMAIN
```

## 3. SSH lewat IAP

Akun Anda perlu role `roles/iap.tunnelResourceAccessor` dan `roles/compute.osLogin`
(atau `roles/compute.osAdminLogin` untuk sudo). Nama VM ada di daftar instance di atas.

```bash
gcloud compute ssh NAMA_VM --tunnel-through-iap --zone=asia-southeast2-a --project=PROJECT_ID
```

Bila health check gagal, periksa log startup script di VM:

```bash
sudo journalctl -u google-startup-scripts.service
```

## 4. State

- [ ] Bucket berisi `terraform/state/default.tfstate`

```bash
gcloud storage ls gs://NAMA_BUCKET/terraform/state/
```
