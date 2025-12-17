output "hue_state_table_created" {
  description = "Indicates whether the hue_state_observations table was successfully created"
  value       = null_resource.create_hue_state_table.id != null
}
