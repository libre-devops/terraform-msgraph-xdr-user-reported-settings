# The YAML the examples recommend, planned with a mocked provider: decoded, passed straight into the
# module, and accepted by its guard. No cloud, no credentials.

mock_provider "msgraph" {}

run "minimal_example" {
  command = plan

  module {
    source = "./examples/minimal"
  }

  override_data {
    target = module.user_reported_settings.data.msgraph_resource.policy
    values = { output = { found = 1, report_to_microsoft = false } }
  }

  assert {
    condition     = output.before.report_to_microsoft == false
    error_message = "The minimal example should show the settings the tenant had."
  }
}

# An example's module cannot be looked into from here, so its file goes straight into this one.
run "minimal_example_sends_one_setting" {
  command = plan

  variables {
    user_reported_settings = yamldecode(file("examples/minimal/settings/user-reported.yaml"))
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1 } }
  }

  assert {
    condition     = msgraph_update_resource.this.body == { isReportToMicrosoftEnabled = true }
    error_message = "The minimal example's file should send report_to_microsoft and nothing else."
  }
}

# With both variables null, as they are by default, the example has to pass the guard.
run "complete_example_without_addresses" {
  command = plan

  module {
    source = "./examples/complete"
  }

  override_data {
    target = module.user_reported_settings.data.msgraph_resource.policy
    values = { output = { found = 0 } }
  }

  assert {
    condition     = var.reporting_mailbox == null && var.sender_address == null
    error_message = "The complete example's addresses should default to null."
  }
}

# Somebody trying the example must not lose the mailbox that the tenant sends its reports to.
run "complete_example_leaves_what_the_portal_holds_alone" {
  command = plan

  variables {
    user_reported_settings = yamldecode(file("examples/complete/settings/user-reported.yaml"))
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1 } }
  }

  assert {
    condition = keys(msgraph_update_resource.this.body) == [
      "isAlwaysReportEnabledForUsers",
      "isAskMeEnabledForUsers",
      "isNeverReportEnabledForUsers",
      "isOrganizationBrandingEnabled",
      "isReportToMicrosoftEnabled",
    ]
    error_message = "The complete example's file should send the five switches that stand alone, and no other."
  }
}

# A check warns about an address whose switch is not on, and a warning fails a run that does not expect
# it, so a clean plan here shows that each variable turns its own switch on.
run "complete_example_with_addresses" {
  command = plan

  module {
    source = "./examples/complete"
  }

  variables {
    reporting_mailbox = "reports@example.com"
    sender_address    = "security@example.com"
  }

  override_data {
    target = module.user_reported_settings.data.msgraph_resource.policy
    values = { output = { found = 1, custom_sender = true, reporting_mailbox = "reports@example.com", sender_address = "security@example.com" } }
  }

  assert {
    condition     = output.before.reporting_mailbox == "reports@example.com"
    error_message = "The complete example should show the mailbox the tenant had."
  }
}

# Straight from yamldecode, with every key the schema allows.
run "every_setting" {
  command = plan

  variables {
    send_every_setting     = true
    user_reported_settings = yamldecode(file("tests/fixtures/valid/every-setting.yaml"))
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1 } }
  }

  assert {
    condition = msgraph_update_resource.this.body == {
      customizedNotificationSenderEmailAddress = "security@example.com"
      customizedReportRecipientEmailAddress    = "reported-emails@example.com"
      isAlwaysReportEnabledForUsers            = true
      isAskMeEnabledForUsers                   = true
      isCustomizedMessageEnabled               = true
      isCustomizedMessageEnabledForPhishing    = true
      isCustomizedNotificationSenderEnabled    = true
      isNeverReportEnabledForUsers             = false
      isOrganizationBrandingEnabled            = true
      isReportFromQuarantineEnabled            = true
      isReportToCustomizedEmailAddressEnabled  = true
      isReportToMicrosoftEnabled               = true
      isReviewEmailNotificationEnabled         = true
    }
    error_message = "Every setting in the file should reach Graph under its own property."
  }

  assert {
    condition     = keys(jsondecode(file("schema/user-reported-settings.schema.json")).properties) == keys(yamldecode(file("tests/fixtures/valid/every-setting.yaml"))) && keys(output.before) == keys(yamldecode(file("tests/fixtures/valid/every-setting.yaml")))
    error_message = "The schema, the module and the fixture should name the same thirteen settings."
  }

  assert {
    condition     = alltrue([for address in ["reporting_mailbox", "sender_address"] : jsondecode(file("schema/user-reported-settings.schema.json")).properties[address].pattern == local.address_pattern])
    error_message = "The schema and the module should hold an address to the same pattern."
  }
}

run "addresses_set_in_the_portal" {
  command = plan

  variables {
    user_reported_settings = yamldecode(file("tests/fixtures/valid/addresses-set-in-the-portal.yaml"))
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1, custom_sender = true, reporting_mailbox = "old-soc@example.com", sender_address = "old-sender@example.com" } }
  }

  assert {
    condition     = msgraph_update_resource.this.body == { isReportToCustomizedEmailAddressEnabled = true }
    error_message = "A file with both switches and no address should use the addresses the tenant has, and send the one switch that Graph changes."
  }
}

run "no_addresses" {
  command = plan

  variables {
    user_reported_settings = yamldecode(file("tests/fixtures/valid/no-addresses.yaml"))
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1, report_to_mailbox = true, reporting_mailbox = "" } }
  }

  assert {
    condition     = msgraph_update_resource.this.body == { isReportToCustomizedEmailAddressEnabled = true }
    error_message = "An empty address in the file means none. It should match a policy that names none, and never be sent."
  }

  expect_failures = [check.a_mailbox_is_named]
}
