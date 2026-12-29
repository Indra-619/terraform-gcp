output "network_id" {
  description = "Network id"
  value       = google_compute_network.vpc_network.id
}

output "network_name" {
  description = "Network name"
  value       = google_compute_network.vpc_network.name
}

output "subnet_id" {
  description = "Subnet id"
  value       = google_compute_subnetwork.subnet.id
}

output "subnet_name" {
  description = "Subnet name"
  value       = google_compute_subnetwork.subnet.name
}
