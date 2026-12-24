output "before" {
  description = "The settings as the plan of the first apply read them, or null when the tenant had no policy."
  value       = module.user_reported_settings.before
}

output "user_reported_settings" {
  description = "All thirteen settings as a finished apply leaves them: the ones that are sent, and the rest as the plan read them."
  value       = module.user_reported_settings.user_reported_settings
}
