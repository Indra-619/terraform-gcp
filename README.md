# Terraform GCP: web server dengan autoscaling group dan HTTPS load balancer

![Terraform](https://img.shields.io/badge/terraform-%235835CC.svg?style=for-the-badge&logo=terraform&logoColor=white)
![Google Cloud](https://img.shields.io/badge/GoogleCloud-%234285F4.svg?style=for-the-badge&logo=google-cloud&logoColor=white)

Infrastruktur web (nginx) di Google Cloud: VM privat dalam managed instance group, di belakang
load balancer HTTPS global.

## Arsitektur

```text
Internet -> Global HTTPS LB (Cloud Armor) -> Managed Instance Group (VM tanpa IP publik)
                                                        |
                                                   Cloud NAT -> Internet (apt-get)
```

| Bagian | Isi |
|---|---|
| Jaringan | VPC, subnet `10.0.0.0/24` dengan Private Google Access, Cloud Router dan NAT, firewall |
| Compute | Instance template Ubuntu 22.04 (Shielded VM, OS Login), MIG zonal dengan autohealing dan rolling update |
| Load balancer | IP statis, sertifikat terkelola Google, TLS 1.2+, redirect HTTP ke HTTPS, log request |
| Cloud Armor | Aturan WAF (XSS, SQLi, RCE), rate limit 100 request per menit per IP, Adaptive Protection |

- Jumlah instance tetap (`instance_count`); belum ada autoscaler.
- VM `dev` dan `staging` bersifat preemptible: bisa dihentikan GCP kapan saja. `production` tidak.
- Semua VM berada di satu zone.

## Prasyarat

- Terraform 1.9 atau lebih baru (di bawah 2.0)
- Google Cloud SDK (`gcloud`)
- Project GCP dengan billing aktif
- Domain yang DNS-nya bisa Anda ubah

## Cara pakai

Login dan aktifkan API:

```bash
gcloud auth application-default login
```

```bash
gcloud services enable compute.googleapis.com iap.googleapis.com oslogin.googleapis.com --project=PROJECT_ID
```

Buat bucket untuk state (sekali saja):

```bash
gcloud storage buckets create gs://NAMA_BUCKET --project=PROJECT_ID --location=asia-southeast2 --uniform-bucket-level-access
```

```bash
gcloud storage buckets update gs://NAMA_BUCKET --versioning
```

Siapkan variabel, lalu isi `infrastructure/terraform.tfvars`:

```bash
cp infrastructure/terraform.tfvars.example infrastructure/terraform.tfvars
```

Init, plan, dan apply:

```bash
make init BUCKET=NAMA_BUCKET
```

```bash
cd infrastructure
```

```bash
terraform plan -out=tfplan
```

```bash
terraform apply tfplan
```

Setelah apply, arahkan A record domain ke output `load_balancer_ip`. Sertifikat aktif setelah DNS
terbaca; ini bisa memakan waktu sampai beberapa jam.

**Biaya:** VM, load balancer, Cloud NAT, dan Cloud Armor menimbulkan biaya selama resource ada.

Hapus semuanya bila sudah tidak dipakai (dari folder `infrastructure`):

```bash
terraform destroy
```

## Variabel

| Nama | Bawaan | Keterangan |
|---|---|---|
| `project_id` | wajib | ID project GCP |
| `domain_name` | wajib | Domain untuk sertifikat SSL |
| `company_name` | `indra` | Awalan nama resource |
| `environment` | `dev` | `dev`, `staging`, atau `production` |
| `service_name` | `web-server` | Nama layanan |
| `region` | `asia-southeast2` | Region |
| `zone` | `asia-southeast2-a` | Harus berada di dalam `region` |
| `machine_type` | `e2-medium` | Tipe VM |
| `instance_count` | `2` | 1 sampai 10 |

`company_name` dan `service_name` hanya huruf kecil, angka, dan tanda hubung. Gabungan
`company_name-environment-service_name` maksimal 38 karakter.

Output: `load_balancer_ip`, `load_balancer_https_url`, `instance_group_link`.

## Pengembangan

```bash
make fmt
```

```bash
make validate
```

Test memakai provider tiruan, tanpa akses ke GCP (jalankan setelah `make validate`):

```bash
cd infrastructure && terraform test
```

`make fmt` hanya memeriksa format; untuk memperbaikinya jalankan `terraform fmt -recursive`.

## CI

Setiap push ke `main` dan PR menjalankan format, validate, test, TFLint, scan Trivy (gagal bila ada
temuan CRITICAL atau HIGH), dan scan secret.

Job `plan` hanya berjalan pada PR dari repo ini bila variable `GCP_PROJECT_ID` sudah diisi:

| Jenis | Nama |
|---|---|
| Variable | `GCP_PROJECT_ID`, `TF_STATE_BUCKET`, `DOMAIN_NAME` |
| Secret | `GCP_WORKLOAD_IDENTITY_PROVIDER`, `GCP_SERVICE_ACCOUNT_EMAIL` |

Log job di repo publik bisa dibaca siapa saja, termasuk isi plan.

## Struktur

```text
.
├── Makefile
├── setup.sh
├── docs/
│   ├── CONTRIBUTING.md
│   └── TESTING.md
└── infrastructure/
    ├── main.tf  variables.tf  outputs.tf  provider.tf  backend.tf
    ├── tests/safety.tftest.hcl
    └── modules/
        ├── network/
        ├── compute/
        └── lb/
```

## Dokumentasi

- [Panduan kontribusi](docs/CONTRIBUTING.md)
- [Verifikasi setelah deploy](docs/TESTING.md)
