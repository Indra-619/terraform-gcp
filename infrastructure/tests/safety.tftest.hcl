# Offline: provider tiruan, tidak menyentuh GCP.
mock_provider "google" {
  mock_resource "google_compute_global_address" {
    defaults = {
      address = "203.0.113.10"
    }
  }
}

run "load_balancer" {
  command = apply

  module {
    source = "./modules/lb"
  }

  variables {
    company_name   = "test"
    environment    = "dev"
    service_name   = "web"
    instance_group = "group"
    domain_name    = "web.example.com"
  }

  assert {
    condition     = google_compute_global_forwarding_rule.https.ip_address == google_compute_global_address.default.address && google_compute_global_forwarding_rule.http.ip_address == google_compute_global_address.default.address
    error_message = "Forwarding rule harus memakai IP yang direservasi."
  }

  assert {
    condition     = anytrue([for r in google_compute_security_policy.default.rule : r.priority == 2147483647])
    error_message = "Default rule Cloud Armor wajib ada."
  }

  assert {
    condition = alltrue([for k in ["xss", "sqli", "rce"] : anytrue([
      for r in google_compute_security_policy.default.rule :
      r.action == "deny(403)" && anytrue([for m in r.match : anytrue([for e in m.expr : strcontains(e.expression, "'${k}-v33-stable'")])])
    ])])
    error_message = "Aturan WAF XSS, SQLi, dan RCE wajib memblokir."
  }

  assert {
    condition     = endswith(google_compute_managed_ssl_certificate.default.name, substr(md5("web.example.com"), 0, 8))
    error_message = "Nama sertifikat harus mengikuti domain."
  }

  assert {
    condition     = google_compute_ssl_policy.default.min_tls_version == "TLS_1_2"
    error_message = "TLS minimum 1.2."
  }
}

run "jaringan" {
  command = apply

  module {
    source = "./modules/network"
  }

  variables {
    region       = "asia-southeast2"
    company_name = "test"
    environment  = "dev"
    service_name = "web"
  }

  assert {
    condition     = !contains(google_compute_firewall.allow_http.source_ranges, "0.0.0.0/0")
    error_message = "Port 80 tidak boleh terbuka ke internet."
  }

  assert {
    condition     = google_compute_firewall.allow_ssh_iap.source_ranges == toset(["35.235.240.0/20"])
    error_message = "SSH hanya dari IAP."
  }

  assert {
    condition     = google_compute_router_nat.nat.source_subnetwork_ip_ranges_to_nat == "ALL_SUBNETWORKS_ALL_IP_RANGES"
    error_message = "NAT wajib ada untuk VM tanpa IP publik."
  }
}

run "tanpa_ip_publik" {
  command = plan

  module {
    source = "./modules/compute"
  }

  variables {
    company_name   = "test"
    environment    = "dev"
    service_name   = "web"
    machine_type   = "e2-medium"
    region         = "asia-southeast2"
    zone           = "asia-southeast2-a"
    network_id     = "net"
    subnet_id      = "subnet"
    instance_count = 2
    labels         = {}
  }

  assert {
    condition     = length(google_compute_instance_template.default.network_interface[0].access_config) == 0
    error_message = "VM tidak boleh punya IP publik."
  }

  assert {
    condition = (
      google_compute_instance_group_manager.default.update_policy[0].type == "PROACTIVE" &&
      google_compute_instance_group_manager.default.update_policy[0].max_unavailable_fixed == 0
    )
    error_message = "Template baru harus diterapkan bertahap tanpa downtime."
  }
}

run "domain_tidak_valid" {
  command = plan

  variables {
    project_id  = "example-project"
    domain_name = "https://salah"
  }

  expect_failures = [var.domain_name]
}

run "nama_maksimal_diterima" {
  command = plan

  variables {
    project_id   = "example-project"
    domain_name  = "web.example.com"
    environment  = "production"
    service_name = "customer-api-gateway1"
  }
}

run "nama_terlalu_panjang" {
  command = plan

  variables {
    project_id   = "example-project"
    domain_name  = "web.example.com"
    environment  = "production"
    service_name = "customer-api-gateway12"
  }

  expect_failures = [var.service_name]
}

run "company_name_tidak_valid" {
  command = plan

  variables {
    project_id   = "example-project"
    domain_name  = "web.example.com"
    company_name = "Indra_Co"
  }

  expect_failures = [var.company_name]
}

run "service_name_tidak_valid" {
  command = plan

  variables {
    project_id   = "example-project"
    domain_name  = "web.example.com"
    service_name = "Web_Server"
  }

  expect_failures = [var.service_name]
}

run "zone_di_luar_region" {
  command = plan

  variables {
    project_id  = "example-project"
    domain_name = "web.example.com"
    region      = "us-central1"
  }

  expect_failures = [var.zone]
}
