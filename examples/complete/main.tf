# The YAML uses the module's input names, so it passes straight in. The two addresses belong to one
# tenant, so they are input variables, and each one given adds its switch. The plan checks that the
# tenant's policy holds the address, and that its custom sender is on. Without it, both stay as they are.
module "user_reported_settings" {
  source = "../.."

  # Creates the policy in a tenant that has none, and does nothing in one that has.
  create_policy = true

  user_reported_settings = merge(
    yamldecode(file("${path.module}/settings/user-reported.yaml")),
    var.reporting_mailbox == null ? null : { report_to_mailbox = true, reporting_mailbox = var.reporting_mailbox },
    var.sender_address == null ? null : { custom_sender = true, sender_address = var.sender_address },
  )
}
