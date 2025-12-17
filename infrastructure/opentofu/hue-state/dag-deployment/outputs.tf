output "hue_state_schedule_configured" {
  description = "Indicates whether the hue_state_schedule variable was configured"
  value       = null_resource.set_hue_state_schedule.id != null
}

output "dag_verified" {
  description = "Indicates whether the DAG was found in Airflow"
  value       = null_resource.verify_dag_loaded.id != null
}

output "hue_config_verified" {
  description = "Indicates whether Hue Bridge configuration was verified"
  value       = null_resource.verify_hue_config.id != null
}
