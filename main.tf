# The tenant's policy as it is now: whether there is one, and every setting in it.
data "msgraph_resource" "policy" {
  url         = local.policies_url
  api_version = var.api_version

  response_export_values = merge(
    { found = "length(value)" },
    { for name, property in local.properties : name => "value[0].${property}" },
  )

  retry = length(coalesce(var.retry_error_message_regex, [])) == 0 ? null : { error_message_regex = var.retry_error_message_regex }

  timeouts {
    read = var.timeouts.read
  }
}

# Every problem fails the plan here, each with its own message, so they all show in one run. A setting
# that another resource gives in the same run is not known until the apply, so each one has a check of its
# own and hides nothing else.
resource "terraform_data" "guard" {
  lifecycle {
    precondition {
      condition     = var.create_policy || local.current != null
      error_message = "The tenant has no policy for user-reported emails yet, so there is nothing to change. Set create_policy = true to create it, or open the User reported settings page in the Defender portal once, which creates it with other values, then plan again."
    }

    precondition {
      condition     = length(local.body) > 0
      error_message = "user_reported_settings has nothing to send. Give at least one setting that is sent, with the value it should have in the tenant. The seven that are only compared with the policy do not count, unless send_every_setting is true."
    }

    precondition {
      condition     = !var.create_policy || local.current != null || var.user_reported_settings.report_to_microsoft != null
      error_message = "create_policy needs user_reported_settings.report_to_microsoft, because Graph does not create a policy without it. Set it to true or false."
    }

    # The settings that are only checked have to be as they are given already. Letting one pass would leave
    # the tenant with another value than the configuration says.
    precondition {
      condition     = var.send_every_setting || local.held.custom_messages
      error_message = local.not_held.custom_messages
    }

    precondition {
      condition     = var.send_every_setting || local.held.custom_messages_for_phishing_only
      error_message = local.not_held.custom_messages_for_phishing_only
    }

    precondition {
      condition     = var.send_every_setting || local.held.custom_sender
      error_message = local.not_held.custom_sender
    }

    precondition {
      condition     = var.send_every_setting || local.held.notify_after_review
      error_message = local.not_held.notify_after_review
    }

    precondition {
      condition     = var.send_every_setting || local.held.report_from_quarantine
      error_message = local.not_held.report_from_quarantine
    }

    precondition {
      condition     = var.send_every_setting || local.held.reporting_mailbox
      error_message = local.not_held.reporting_mailbox
    }

    precondition {
      condition     = var.send_every_setting || local.held.sender_address
      error_message = local.not_held.sender_address
    }

    # What Graph is known to refuse, for a caller who sends every setting. The address may be the tenant's own,
    # so the policy is judged as the apply would leave it.
    precondition {
      condition     = !var.send_every_setting || var.user_reported_settings.custom_sender != true || try(length(local.after.sender_address), 0) > 0
      error_message = "The policy would use a custom sender (custom_sender) but have no address to send from. Set one on the User reported settings page in the Defender portal, or leave custom_sender out."
    }

    precondition {
      condition     = !var.send_every_setting || !contains([var.user_reported_settings.reporting_mailbox, var.user_reported_settings.sender_address], "")
      error_message = "send_every_setting would send an empty address, and Graph answers that with a 500. Leave it out. To clear an address that the policy holds, use the User reported settings page in the Defender portal."
    }

    precondition {
      condition     = var.user_reported_settings.reporting_mailbox == null || can(regex(local.address_pattern, var.user_reported_settings.reporting_mailbox))
      error_message = "user_reported_settings.reporting_mailbox is not an email address. ${local.how_to_write_an_address}"
    }

    precondition {
      condition     = var.user_reported_settings.sender_address == null || can(regex(local.address_pattern, var.user_reported_settings.sender_address))
      error_message = "user_reported_settings.sender_address is not an email address. ${local.how_to_write_an_address}"
    }
  }
}

# The policy, for a tenant that has none. Graph creates it with a POST, which must be sent once, and
# the provider runs an action again for any change to it, a new timeout included. ignore_changes
# stops that. A tenant that has a policy gets a read here instead of a POST, so that create_policy
# never touches settings somebody else made. retry_error_message_regex is left out: the provider
# matches it against successful answers too, and a match would send the POST again.
resource "msgraph_resource_action" "create_policy" {
  count = var.create_policy ? 1 : 0

  resource_url = local.policies_url
  method       = local.current == null ? "POST" : "GET"
  when         = "apply"
  api_version  = var.api_version
  body         = local.current == null ? local.body : null

  timeouts {
    create = var.timeouts.create
    delete = var.timeouts.delete
  }

  lifecycle {
    ignore_changes = all
  }

  depends_on = [terraform_data.guard]
}

# The settings to go back to: as the plan of the first apply read them. They are recorded ahead of the
# PATCH, because Graph can take a change that Terraform loses: the answer comes too late, or somebody stops
# the apply. The next apply would then record this module's own values as the tenant's. Without
# ignore_changes, every later plan would do the same.
resource "terraform_data" "before" {
  input = try(msgraph_resource_action.create_policy[0].method, "GET") == "POST" ? null : local.current

  lifecycle {
    ignore_changes = [input]
  }

  depends_on = [terraform_data.guard, msgraph_resource_action.create_policy]
}

# The settings. PATCH changes only the properties it carries, and msgraph_update_resource sends
# nothing when it is destroyed, so the policy and everything else in it stay with the tenant. It
# reads the policy on every plan, so a change made in the portal to a setting given here shows as a
# change to put back.
resource "msgraph_update_resource" "this" {
  url                     = local.policy_url
  api_version             = var.api_version
  body                    = local.body
  update_method           = "PATCH"
  ignore_missing_property = var.ignore_missing_property
  response_export_values  = local.properties

  retry = length(coalesce(var.retry_error_message_regex, [])) == 0 ? null : { error_message_regex = var.retry_error_message_regex }

  timeouts {
    create = var.timeouts.create
    delete = var.timeouts.delete
    read   = var.timeouts.read
    update = var.timeouts.update
  }

  lifecycle {
    # A policy deleted after create_policy has run is not made again, and Graph would answer the PATCH
    # with a bare 404. On the first run the step's id is not known until the apply, so this only stops
    # a later plan. It is here and not on the step itself, where a POST that failed would set it off too.
    precondition {
      condition     = terraform.applying || local.current != null || try(msgraph_resource_action.create_policy[0].id, "") == ""
      error_message = "The tenant's policy for user-reported emails is gone, or Graph does not list it yet, and create_policy has already run, which it does only once. If the policy was created in the last few minutes, wait and plan again. Otherwise open the User reported settings page in the Defender portal once, which creates it, or run terraform state rm on msgraph_resource_action.create_policy[0] in this module so that the next apply creates the policy."
    }
  }

  depends_on = [terraform_data.guard, terraform_data.before]
}
