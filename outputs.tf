output "before" {
  description = <<DESC
The thirteen settings as the plan of this module's first apply read them, under the input's names, for
putting them back. Null when the tenant had no policy. The state keeps them, so on every later plan they are
still the first ones, not the ones the next apply would replace. Destroy removes them with the rest of the
state.
DESC
  value       = terraform_data.before.input
}

output "user_reported_settings" {
  description = <<DESC
All thirteen settings as a finished apply leaves them, under the input's names: the ones that are sent as this
configuration gives them, and the rest as the plan read them. After an apply that failed it already shows the
values that were to be sent. A setting changed in the portal that this configuration does not send shows in a
plan as a change to this output only.
DESC
  # What is sent comes first, because Graph shows a change some seconds after it accepts it, and a read
  # straight after the PATCH can still give the old value. The rest is what this plan read, so the plan can
  # already show it. A policy that this apply creates is not in there, and the provider reads it afterwards.
  # One of the two is looked up, and not chosen with a conditional, which would be sensitive when either is.
  value = {
    for name in keys(local.properties) : name => {
      true  = var.user_reported_settings[name]
      false = try(local.current[name], msgraph_update_resource.this.output[name], null)
    }[local.sent[name]]
  }
}
