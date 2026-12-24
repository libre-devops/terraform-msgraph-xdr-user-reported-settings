# Plan-time tests with a mocked msgraph provider: no cloud, no credentials. The read of the tenant's
# policy is overridden with what Graph would return, so the tests pin exactly what the module sends,
# what it leaves alone, what it refuses and what it warns about.

mock_provider "msgraph" {}

# A policy somebody else set up: reports go to a mailbox and not to Microsoft.
override_data {
  target = data.msgraph_resource.policy
  values = {
    output = {
      found                             = 1
      always_report                     = true
      ask_before_reporting              = false
      custom_messages                   = false
      custom_messages_for_phishing_only = false
      custom_sender                     = false
      never_report                      = true
      notify_after_review               = true
      organization_branding             = false
      report_from_quarantine            = true
      report_to_mailbox                 = true
      report_to_microsoft               = false
      reporting_mailbox                 = "old-soc@example.com"
      sender_address                    = null
    }
  }
}

variables {
  user_reported_settings = {
    report_to_microsoft = true
    never_report        = false
  }
}

# ---- what is read -------------------------------------------------------------------------------

run "the_read_asks_for_every_setting" {
  command = plan

  assert {
    condition     = data.msgraph_resource.policy.url == "security/threatSubmission/emailThreatSubmissionPolicies"
    error_message = "The read should list the tenant's policies."
  }

  # Written out, so that a wrong name in the module cannot agree with itself.
  assert {
    condition = data.msgraph_resource.policy.response_export_values == tomap({
      found                             = "length(value)"
      always_report                     = "value[0].isAlwaysReportEnabledForUsers"
      ask_before_reporting              = "value[0].isAskMeEnabledForUsers"
      custom_messages                   = "value[0].isCustomizedMessageEnabled"
      custom_messages_for_phishing_only = "value[0].isCustomizedMessageEnabledForPhishing"
      custom_sender                     = "value[0].isCustomizedNotificationSenderEnabled"
      never_report                      = "value[0].isNeverReportEnabledForUsers"
      notify_after_review               = "value[0].isReviewEmailNotificationEnabled"
      organization_branding             = "value[0].isOrganizationBrandingEnabled"
      report_from_quarantine            = "value[0].isReportFromQuarantineEnabled"
      report_to_mailbox                 = "value[0].isReportToCustomizedEmailAddressEnabled"
      report_to_microsoft               = "value[0].isReportToMicrosoftEnabled"
      reporting_mailbox                 = "value[0].customizedReportRecipientEmailAddress"
      sender_address                    = "value[0].customizedNotificationSenderEmailAddress"
    })
    error_message = "The read should count the policies, and take each setting from the first one."
  }

  assert {
    condition     = { for name, path in msgraph_update_resource.this.response_export_values : "value[0].${path}" => name } == { for name, path in data.msgraph_resource.policy.response_export_values : path => name if name != "found" }
    error_message = "The update should read the same thirteen settings back."
  }
}

# ---- what is sent -------------------------------------------------------------------------------

run "only_the_settings_given_are_sent" {
  command = plan

  assert {
    condition     = msgraph_update_resource.this.body == { isNeverReportEnabledForUsers = false, isReportToMicrosoftEnabled = true }
    error_message = "The body should hold the two settings given and nothing else: Graph would write anything more over the tenant's own."
  }

  assert {
    condition     = msgraph_update_resource.this.url == "security/threatSubmission/emailThreatSubmissionPolicies/DefaultReportSubmissionPolicy"
    error_message = "The settings should go to the tenant's one policy."
  }

  assert {
    condition     = msgraph_update_resource.this.update_method == "PATCH" && msgraph_update_resource.this.api_version == "beta"
    error_message = "The settings should go out with PATCH, through Graph beta."
  }

  assert {
    condition     = msgraph_update_resource.this.ignore_missing_property == false
    error_message = "By default an address cleared in the portal should count as a change."
  }

  assert {
    condition     = msgraph_update_resource.this.timeouts.create == "5m" && msgraph_update_resource.this.timeouts.update == "5m"
    error_message = "By default a PATCH that Graph keeps answering with 500 should give up after five minutes, not the provider's thirty."
  }

  assert {
    condition     = length(msgraph_resource_action.create_policy) == 0
    error_message = "Nothing should be created unless create_policy asks for it."
  }

  # Known at plan, so a caller can use it in a count, and the plan shows what will change for users.
  assert {
    condition     = alltrue([for name, value in output.user_reported_settings : value == (name == "never_report" ? false : name == "report_to_microsoft" ? true : data.msgraph_resource.policy.output[name])]) && length(output.user_reported_settings) == 13
    error_message = "The plan should already show all thirteen settings: the two given, and the rest as the policy has them."
  }
}

# A wrapper that passes on its own optional inputs gives null for those nobody set.
run "null_means_the_default" {
  command = plan

  variables {
    api_version               = null
    create_policy             = null
    ignore_missing_property   = null
    retry_error_message_regex = null
    send_every_setting        = null
    timeouts                  = null
  }

  assert {
    condition     = msgraph_update_resource.this.api_version == "beta" && msgraph_update_resource.this.ignore_missing_property == false && msgraph_update_resource.this.timeouts.update == "5m" && msgraph_update_resource.this.retry == null
    error_message = "A null input should count as one that was not given."
  }

  assert {
    condition     = length(msgraph_resource_action.create_policy) == 0 && var.send_every_setting == false
    error_message = "A null input should count as one that was not given."
  }
}

run "a_sensitive_address_hides_nothing_else" {
  command = plan

  variables {
    user_reported_settings = { report_to_microsoft = true, reporting_mailbox = sensitive("old-soc@example.com") }
  }

  assert {
    condition     = !issensitive(local.body) && msgraph_update_resource.this.body == { isReportToMicrosoftEnabled = true }
    error_message = "The plan should show the settings that are sent, whatever the caller marks as sensitive."
  }

  assert {
    condition     = !issensitive(local.not_held.reporting_mailbox)
    error_message = "Terraform does not show a message that is made from a sensitive value."
  }
}

run "every_setting_goes_to_its_graph_property" {
  command = plan

  variables {
    send_every_setting = true
    user_reported_settings = {
      always_report                     = false
      ask_before_reporting              = true
      custom_messages                   = true
      custom_messages_for_phishing_only = false
      custom_sender                     = true
      never_report                      = false
      notify_after_review               = true
      organization_branding             = false
      report_from_quarantine            = false
      report_to_mailbox                 = true
      report_to_microsoft               = false
      reporting_mailbox                 = "reports@example.com"
      sender_address                    = "security@example.com"
    }
  }

  assert {
    condition = msgraph_update_resource.this.body == {
      customizedNotificationSenderEmailAddress = "security@example.com"
      customizedReportRecipientEmailAddress    = "reports@example.com"
      isAlwaysReportEnabledForUsers            = false
      isAskMeEnabledForUsers                   = true
      isCustomizedMessageEnabled               = true
      isCustomizedMessageEnabledForPhishing    = false
      isCustomizedNotificationSenderEnabled    = true
      isNeverReportEnabledForUsers             = false
      isOrganizationBrandingEnabled            = false
      isReportFromQuarantineEnabled            = false
      isReportToCustomizedEmailAddressEnabled  = true
      isReportToMicrosoftEnabled               = false
      isReviewEmailNotificationEnabled         = true
    }
    error_message = "Each setting should go out under its own Graph property, false as well as true."
  }

  assert {
    condition     = !strcontains(local.how_to_write_an_address, "for none")
    error_message = "An empty address is refused when it would be sent, so the message about an address should not offer one."
  }
}

# Somebody who copies today's settings into the configuration, or puts back the before output, gives all
# thirteen. Graph refuses some of them and ignores others, so only the six it changes may go out.
run "a_setting_the_policy_holds_is_checked_and_not_sent" {
  command = plan

  variables {
    user_reported_settings = {
      always_report                     = true
      ask_before_reporting              = false
      custom_messages                   = false
      custom_messages_for_phishing_only = false
      custom_sender                     = false
      never_report                      = true
      notify_after_review               = true
      organization_branding             = false
      report_from_quarantine            = true
      report_to_mailbox                 = true
      report_to_microsoft               = false
      reporting_mailbox                 = "OLD-SOC@example.com"
      sender_address                    = ""
    }
  }

  assert {
    condition = msgraph_update_resource.this.body == {
      isAlwaysReportEnabledForUsers           = true
      isAskMeEnabledForUsers                  = false
      isNeverReportEnabledForUsers            = true
      isOrganizationBrandingEnabled           = false
      isReportToCustomizedEmailAddressEnabled = true
      isReportToMicrosoftEnabled              = false
    }
    error_message = "The seven settings that are only checked should be compared with the policy and left out of the PATCH. The letter case of an address, and none or an empty one, should make no difference."
  }

  assert {
    condition     = output.user_reported_settings.reporting_mailbox == "old-soc@example.com"
    error_message = "A setting that is not sent should show as the policy has it, not as it is given."
  }
}

# send_every_setting takes the guard out of the way, so that the comparison itself can be looked at. Graph
# leaves out what it has no value for, and a switch with no value is off.
run "every_checked_setting_is_compared" {
  command = plan

  variables {
    send_every_setting = true
    user_reported_settings = {
      custom_messages                   = true
      custom_messages_for_phishing_only = true
      custom_sender                     = true
      notify_after_review               = false
      report_from_quarantine            = false
      reporting_mailbox                 = "somebody-else@example.com"
      sender_address                    = "security@example.com"
    }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1, custom_messages = null, custom_sender = false, notify_after_review = true, report_from_quarantine = true, report_to_mailbox = true, reporting_mailbox = "old-soc@example.com" } }
  }

  assert {
    condition     = length(local.held) == 7 && !anytrue(values(local.held))
    error_message = "All five switches and both addresses differ from the policy."
  }

  assert {
    condition     = alltrue([for name, message in local.not_held : strcontains(message, "The policy has another value for user_reported_settings.${name},")])
    error_message = "Each message should name its own setting."
  }

  assert {
    condition     = [for name, message in local.not_held : name if !strcontains(message, "Defender portal")] == ["custom_messages_for_phishing_only", "notify_after_review"]
    error_message = "Only the two settings that the portal's page has no control for should not send the reader there."
  }
}

run "a_switch_that_graph_leaves_out_is_off" {
  command = plan

  variables {
    send_every_setting     = true
    user_reported_settings = { report_from_quarantine = true }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1 } }
  }

  assert {
    condition     = !local.held.report_from_quarantine
    error_message = "A policy that shows no value for a switch has it off, whatever a new policy starts with."
  }
}

run "the_other_inputs_reach_every_call" {
  command = plan

  variables {
    api_version               = "v1.0"
    create_policy             = true
    ignore_missing_property   = true
    retry_error_message_regex = ["temporarily unavailable"]
    timeouts                  = { create = "1m", delete = "2m", read = "3m", update = "4m" }
  }

  assert {
    condition     = alltrue([for call in [data.msgraph_resource.policy, msgraph_resource_action.create_policy[0], msgraph_update_resource.this] : call.api_version == "v1.0"])
    error_message = "api_version should reach the read, the create and the update."
  }

  assert {
    condition     = alltrue([for call in [data.msgraph_resource.policy, msgraph_update_resource.this] : call.retry.error_message_regex == tolist(["temporarily unavailable"])])
    error_message = "retry_error_message_regex should reach the read and the update."
  }

  assert {
    condition     = msgraph_resource_action.create_policy[0].retry == null
    error_message = "retry_error_message_regex should not reach the create: the provider matches it against a successful answer too, and would send the POST again."
  }

  assert {
    condition     = data.msgraph_resource.policy.timeouts.read == "3m" && msgraph_resource_action.create_policy[0].timeouts.create == "1m" && msgraph_resource_action.create_policy[0].timeouts.delete == "2m"
    error_message = "timeouts should reach the read and the create."
  }

  assert {
    condition     = msgraph_update_resource.this.timeouts.create == "1m" && msgraph_update_resource.this.timeouts.delete == "2m" && msgraph_update_resource.this.timeouts.read == "3m" && msgraph_update_resource.this.timeouts.update == "4m" && msgraph_update_resource.this.ignore_missing_property
    error_message = "timeouts and ignore_missing_property should reach the update."
  }
}

run "an_address_made_in_the_same_run_plans" {
  command = plan

  module {
    source = "./tests/unknown-address"
  }

  variables {
    address = "reports@example.com"
  }

  override_data {
    target = module.user_reported_settings.data.msgraph_resource.policy
    values = { output = { found = 1, reporting_mailbox = "old-soc@example.com" } }
  }

  assert {
    condition     = output.before.reporting_mailbox == "old-soc@example.com"
    error_message = "A plan with an address that is not known yet should succeed, and still show the tenant's old one."
  }

  assert {
    condition     = output.user_reported_settings.report_to_mailbox && output.user_reported_settings.never_report == null
    error_message = "An address that is not known yet should not hide the other settings."
  }
}

run "an_address_made_in_the_same_run_applies" {
  command = apply

  module {
    source = "./tests/unknown-address"
  }

  variables {
    address = "reports@example.com"
  }

  override_data {
    target = module.user_reported_settings.data.msgraph_resource.policy
    values = { output = { found = 1, reporting_mailbox = "old-soc@example.com" } }
  }
}

# ---- a tenant with no policy --------------------------------------------------------------------

run "no_policy_fails_the_plan" {
  command = plan

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 0 } }
  }

  expect_failures = [terraform_data.guard]
}

run "create_policy_posts_the_settings" {
  command = plan

  variables {
    create_policy = true
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 0 } }
  }

  assert {
    condition     = msgraph_resource_action.create_policy[0].method == "POST" && msgraph_resource_action.create_policy[0].resource_url == "security/threatSubmission/emailThreatSubmissionPolicies" && msgraph_resource_action.create_policy[0].when == "apply"
    error_message = "A tenant with no policy should get a POST to the collection."
  }

  assert {
    condition     = msgraph_resource_action.create_policy[0].body == { isNeverReportEnabledForUsers = false, isReportToMicrosoftEnabled = true }
    error_message = "The POST should carry the settings given."
  }

  assert {
    condition     = msgraph_update_resource.this.body == { isNeverReportEnabledForUsers = false, isReportToMicrosoftEnabled = true }
    error_message = "The PATCH should follow the POST with the same settings."
  }

  assert {
    condition     = output.before == null
    error_message = "before should be null when the tenant had no policy."
  }
}

# A policy that does not exist yet is judged by what a new one starts with.
run "create_policy_takes_a_checked_setting_that_a_new_policy_starts_with" {
  command = plan

  variables {
    create_policy = true
    user_reported_settings = {
      custom_messages                   = false
      custom_messages_for_phishing_only = false
      custom_sender                     = false
      notify_after_review               = false
      report_from_quarantine            = true
      report_to_microsoft               = true
      reporting_mailbox                 = ""
      sender_address                    = ""
    }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 0 } }
  }

  assert {
    condition     = msgraph_resource_action.create_policy[0].body == { isReportToMicrosoftEnabled = true }
    error_message = "What a new policy starts with needs nothing sent."
  }

  assert {
    condition     = strcontains(local.not_held.custom_sender, "A new policy starts with another value for user_reported_settings.custom_sender,")
    error_message = "A tenant with no policy should not be told what its policy has."
  }
}

run "create_policy_with_every_setting_posts_the_address_too" {
  command = plan

  variables {
    create_policy          = true
    send_every_setting     = true
    user_reported_settings = { report_to_mailbox = true, report_to_microsoft = true, reporting_mailbox = "reports@example.com" }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 0 } }
  }

  assert {
    condition     = msgraph_resource_action.create_policy[0].body == { customizedReportRecipientEmailAddress = "reports@example.com", isReportToCustomizedEmailAddressEnabled = true, isReportToMicrosoftEnabled = true }
    error_message = "The POST should carry everything that the PATCH after it does."
  }
}

run "create_policy_never_posts_over_a_policy" {
  command = plan

  variables {
    create_policy = true
  }

  assert {
    condition     = msgraph_resource_action.create_policy[0].method == "GET" && msgraph_resource_action.create_policy[0].body == null
    error_message = "A tenant that has a policy should get a read in place of the POST."
  }
}

run "create_policy_asks_for_nothing_where_there_is_a_policy" {
  command = plan

  variables {
    create_policy          = true
    user_reported_settings = { never_report = false }
  }

  assert {
    condition     = msgraph_update_resource.this.body == { isNeverReportEnabledForUsers = false }
    error_message = "report_to_microsoft is needed to create a policy, and this tenant has one."
  }
}

# ---- what is refused ----------------------------------------------------------------------------

run "no_settings_at_all_is_refused" {
  command = plan

  variables {
    user_reported_settings = {}
  }

  expect_failures = [terraform_data.guard]
}

run "an_address_alone_is_refused_because_nothing_would_be_sent" {
  command = plan

  variables {
    user_reported_settings = { reporting_mailbox = "old-soc@example.com" }
  }

  expect_failures = [terraform_data.guard]
}

run "a_mailbox_the_policy_does_not_hold_is_refused" {
  command = plan

  variables {
    user_reported_settings = { report_to_mailbox = true, reporting_mailbox = "new-soc@example.com" }
  }

  expect_failures = [terraform_data.guard]
}

run "a_sender_the_policy_does_not_hold_is_refused" {
  command = plan

  variables {
    user_reported_settings = { report_to_microsoft = true, sender_address = "security@example.com" }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1, custom_sender = true, sender_address = "old-sender@example.com" } }
  }

  expect_failures = [terraform_data.guard]
}

# Each switch has a check of its own, so each needs a run.
run "custom_messages_the_policy_does_not_hold_is_refused" {
  command = plan

  variables {
    user_reported_settings = { custom_messages = true, report_to_microsoft = true }
  }

  expect_failures = [terraform_data.guard]
}

run "custom_messages_for_phishing_only_the_policy_does_not_hold_is_refused" {
  command = plan

  variables {
    user_reported_settings = { custom_messages_for_phishing_only = true, report_to_microsoft = true }
  }

  expect_failures = [terraform_data.guard]
}

run "a_custom_sender_the_policy_does_not_hold_is_refused" {
  command = plan

  variables {
    user_reported_settings = { custom_sender = true, report_to_microsoft = true }
  }

  expect_failures = [terraform_data.guard]
}

run "notify_after_review_the_policy_does_not_hold_is_refused" {
  command = plan

  variables {
    user_reported_settings = { notify_after_review = false, report_to_microsoft = true }
  }

  expect_failures = [terraform_data.guard]
}

run "report_from_quarantine_the_policy_does_not_hold_is_refused" {
  command = plan

  variables {
    user_reported_settings = { report_from_quarantine = false, report_to_microsoft = true }
  }

  expect_failures = [terraform_data.guard]
}

run "a_switch_that_a_new_policy_does_not_start_with_is_refused" {
  command = plan

  variables {
    create_policy          = true
    user_reported_settings = { notify_after_review = true, report_to_microsoft = true }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 0 } }
  }

  expect_failures = [terraform_data.guard]
}

# Graph answers 500 to one, even where the policy holds none.
run "an_empty_address_is_never_sent" {
  command = plan

  variables {
    send_every_setting     = true
    user_reported_settings = { report_to_microsoft = true, reporting_mailbox = "" }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1, reporting_mailbox = "" } }
  }

  expect_failures = [terraform_data.guard]
}

run "an_empty_sender_is_never_sent" {
  command = plan

  variables {
    send_every_setting     = true
    user_reported_settings = { report_to_microsoft = true, sender_address = "" }
  }

  expect_failures = [terraform_data.guard]
}

run "create_policy_without_report_to_microsoft_is_refused" {
  command = plan

  variables {
    create_policy          = true
    user_reported_settings = { never_report = false }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 0 } }
  }

  expect_failures = [terraform_data.guard]
}

run "the_sender_switch_with_no_sender_anywhere_is_refused" {
  command = plan

  variables {
    send_every_setting     = true
    user_reported_settings = { custom_sender = true }
  }

  # An address the tenant holds as an empty string is no address either.
  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1, reporting_mailbox = "old-soc@example.com", sender_address = "" } }
  }

  expect_failures = [terraform_data.guard]
}

run "the_sender_the_tenant_holds_is_enough_for_the_sender_switch" {
  command = plan

  variables {
    send_every_setting     = true
    user_reported_settings = { custom_sender = true }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1, custom_sender = false, sender_address = "security@example.com" } }
  }

  assert {
    condition     = msgraph_update_resource.this.body == { isCustomizedNotificationSenderEnabled = true }
    error_message = "The switch should go out alone, and use the address that the policy holds."
  }
}

run "a_switch_with_no_policy_to_hold_its_address_is_refused" {
  command = plan

  variables {
    create_policy          = true
    send_every_setting     = true
    user_reported_settings = { custom_sender = true, report_to_microsoft = true }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 0 } }
  }

  expect_failures = [terraform_data.guard]
}

# A tenant can already be in that state. That is not this configuration's to complain about, even when it
# sends every setting it gives.
run "a_switch_with_no_address_that_this_configuration_does_not_touch_plans" {
  command = plan

  variables {
    send_every_setting = true
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1, custom_sender = true, report_to_mailbox = true } }
  }

  assert {
    condition     = msgraph_update_resource.this.body == { isNeverReportEnabledForUsers = false, isReportToMicrosoftEnabled = true }
    error_message = "Two settings that have nothing to do with an address should go out."
  }
}

run "a_switch_with_no_address_is_not_refused_when_it_is_only_compared" {
  command = plan

  variables {
    user_reported_settings = { custom_sender = true, report_to_microsoft = true }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1, custom_sender = true } }
  }

  assert {
    condition     = msgraph_update_resource.this.body == { isReportToMicrosoftEnabled = true }
    error_message = "The policy already has custom_sender on, and nothing about it is sent."
  }
}

run "a_reporting_mailbox_that_is_not_an_address_is_refused" {
  command = plan

  variables {
    send_every_setting     = true
    user_reported_settings = { report_to_mailbox = true, reporting_mailbox = "soc-reports" }
  }

  expect_failures = [terraform_data.guard]
}

run "a_sender_that_is_not_an_address_is_refused" {
  command = plan

  variables {
    send_every_setting     = true
    user_reported_settings = { custom_sender = true, sender_address = "Contoso SOC <soc@example.com>" }
  }

  expect_failures = [terraform_data.guard]
}

# Not sent, so the policy holding the same text would let it pass.
run "a_mailbox_that_is_not_an_address_is_refused_though_the_policy_holds_it" {
  command = plan

  variables {
    user_reported_settings = { report_to_mailbox = true, reporting_mailbox = "soc-reports" }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1, reporting_mailbox = "soc-reports" } }
  }

  expect_failures = [terraform_data.guard]
}

run "a_sender_that_is_not_an_address_is_refused_though_the_policy_holds_it" {
  command = plan

  variables {
    user_reported_settings = { report_to_microsoft = true, sender_address = "security" }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1, custom_sender = true, sender_address = "security" } }
  }

  expect_failures = [terraform_data.guard]
}

run "an_unknown_api_version_is_refused" {
  command = plan

  variables {
    api_version = "v2.0"
  }

  expect_failures = [var.api_version]
}

run "a_retry_expression_that_matches_an_answer_that_worked_is_refused" {
  command = plan

  variables {
    retry_error_message_regex = ["temporarily unavailable", "(?i)unavailable"]
  }

  expect_failures = [var.retry_error_message_regex]
}

# ^ stands for the start of an answer, and the PATCH is not the first one.
run "a_retry_expression_that_matches_the_start_of_an_answer_is_refused" {
  command = plan

  variables {
    retry_error_message_regex = ["^PATCH"]
  }

  expect_failures = [var.retry_error_message_regex]
}

# The provider looks at the body too, and an error often names a property.
run "a_retry_expression_that_matches_the_name_of_a_setting_is_refused" {
  command = plan

  variables {
    retry_error_message_regex = ["isReportToMicrosoftEnabled"]
  }

  expect_failures = [var.retry_error_message_regex]
}

# The provider refuses an empty list, with an error that does not name the input.
run "no_retry_expressions_means_none" {
  command = plan

  variables {
    retry_error_message_regex = []
  }

  assert {
    condition     = data.msgraph_resource.policy.retry == null && msgraph_update_resource.this.retry == null
    error_message = "An empty list should count as one that was not given."
  }
}

run "a_retry_expression_that_is_null_is_refused" {
  command = plan

  variables {
    retry_error_message_regex = [null]
  }

  expect_failures = [var.retry_error_message_regex]
}

run "a_retry_expression_that_is_not_one_is_refused" {
  command = plan

  variables {
    retry_error_message_regex = ["temporarily (unavailable"]
  }

  expect_failures = [var.retry_error_message_regex]
}

# A 404 is how Graph says that the policy is gone.
run "a_retry_on_a_404_is_refused" {
  command = plan

  variables {
    retry_error_message_regex = ["(?i)does not exist"]
  }

  expect_failures = [var.retry_error_message_regex]
}

# One run can only show that a whole list is refused, so the words are looked for here.
run "the_answers_not_to_retry" {
  command = plan

  assert {
    condition = alltrue([
      for expression in ["^GET .*Policies$", "^GET .*DefaultReportSubmissionPolicy", "^PATCH", "/beta/", "(?i)policy", "(?i)email", "200", "OK", "204", "(?i)content", "(?i)error", "(?i)unavailable", "(?i)response", "no body", "^GET https", "customizedReportRecipientEmailAddress", "^RESPONSE 404: 404 Not Found", "^ERROR CODE: ResourceNotFound", "\"code\"", "message", "innerError", "request-id"] :
      can(regex("(?m)${expression}", local.answers_not_to_retry))
    ])
    error_message = "Each of these is in an answer that worked, or in the 404 for a policy that is gone."
  }
}

# ---- what is warned about -----------------------------------------------------------------------

# How a tenant starts out: reports go to a mailbox and none is named, which means the global
# administrator's. That has to plan and apply, so it only warns.
run "the_mailbox_switch_with_no_mailbox_named_warns" {
  command = plan

  variables {
    user_reported_settings = { report_to_mailbox = true }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1, report_to_mailbox = true, reporting_mailbox = "", sender_address = "old-sender@example.com" } }
  }

  expect_failures = [check.a_mailbox_is_named]
}

run "a_mailbox_switch_that_somebody_else_turned_on_does_not_warn" {
  command = plan

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1, report_to_mailbox = true, reporting_mailbox = "" } }
  }

  assert {
    condition     = msgraph_update_resource.this.body == { isNeverReportEnabledForUsers = false, isReportToMicrosoftEnabled = true }
    error_message = "Only the settings given should go out."
  }
}

run "the_mailbox_switch_in_a_tenant_with_no_policy_warns" {
  command = plan

  variables {
    create_policy          = true
    user_reported_settings = { report_to_mailbox = true, report_to_microsoft = true }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 0 } }
  }

  expect_failures = [check.a_mailbox_is_named]
}

run "a_mailbox_the_tenant_has_switched_off_warns" {
  command = plan

  variables {
    send_every_setting     = true
    user_reported_settings = { report_to_microsoft = true, reporting_mailbox = "reports@example.com" }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1, report_to_mailbox = false } }
  }

  expect_failures = [check.addresses_are_used]
}

# Graph leaves a switch out that it has no value for, and one with no value is off.
run "a_mailbox_whose_switch_the_policy_leaves_out_warns" {
  command = plan

  variables {
    send_every_setting     = true
    user_reported_settings = { report_to_microsoft = true, reporting_mailbox = "reports@example.com" }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1 } }
  }

  expect_failures = [check.addresses_are_used]
}

run "a_sender_whose_switch_the_policy_leaves_out_warns" {
  command = plan

  variables {
    send_every_setting     = true
    user_reported_settings = { report_to_microsoft = true, sender_address = "security@example.com" }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1 } }
  }

  expect_failures = [check.addresses_are_used]
}

run "a_mailbox_behind_the_tenants_own_switch_does_not_warn" {
  command = plan

  variables {
    send_every_setting     = true
    user_reported_settings = { reporting_mailbox = "reports@example.com" }
  }

  assert {
    condition     = msgraph_update_resource.this.body == { customizedReportRecipientEmailAddress = "reports@example.com" }
    error_message = "The tenant sends reports to a mailbox, so a new one is used and there is nothing to warn about."
  }
}

run "a_mailbox_whose_switch_is_off_warns" {
  command = plan

  variables {
    user_reported_settings = { report_to_microsoft = true, report_to_mailbox = false, reporting_mailbox = "old-soc@example.com" }
  }

  expect_failures = [check.addresses_are_used]
}

run "a_sender_the_tenant_has_switched_off_warns" {
  command = plan

  variables {
    send_every_setting     = true
    user_reported_settings = { sender_address = "security@example.com" }
  }

  expect_failures = [check.addresses_are_used]
}

run "a_sender_behind_the_tenants_own_switch_does_not_warn" {
  command = plan

  variables {
    send_every_setting     = true
    user_reported_settings = { sender_address = "security@example.com" }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1, custom_sender = true } }
  }

  assert {
    condition     = msgraph_update_resource.this.body == { customizedNotificationSenderEmailAddress = "security@example.com" }
    error_message = "The tenant uses a custom sender, so a new one is used and there is nothing to warn about."
  }
}

run "a_sender_whose_switch_is_off_warns" {
  command = plan

  variables {
    send_every_setting     = true
    user_reported_settings = { custom_sender = false, sender_address = "security@example.com" }
  }

  expect_failures = [check.addresses_are_used]
}

run "reports_that_go_nowhere_warn" {
  command = plan

  variables {
    user_reported_settings = { report_to_mailbox = false, report_to_microsoft = false }
  }

  expect_failures = [check.reports_go_somewhere]
}

# The tenant does not send reports to Microsoft, so its mailbox was the last place they went.
run "turning_off_the_last_destination_warns" {
  command = plan

  variables {
    user_reported_settings = { report_to_mailbox = false }
  }

  expect_failures = [check.reports_go_somewhere]
}

run "turning_off_the_last_destination_the_other_way_round_warns" {
  command = plan

  variables {
    user_reported_settings = { report_to_microsoft = false }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1, report_to_mailbox = false, report_to_microsoft = true } }
  }

  expect_failures = [check.reports_go_somewhere]
}

run "turning_off_one_destination_where_the_policy_leaves_out_the_other_warns" {
  command = plan

  variables {
    user_reported_settings = { report_to_microsoft = false }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1 } }
  }

  expect_failures = [check.reports_go_somewhere]
}

run "one_destination_off_does_not_warn" {
  command = plan

  variables {
    user_reported_settings = { report_to_microsoft = false }
  }

  assert {
    condition     = msgraph_update_resource.this.body == { isReportToMicrosoftEnabled = false }
    error_message = "The tenant sends reports to a mailbox, so one destination off is not a warning."
  }
}

# Off both ways already, and this configuration has nothing to do with it.
run "somebody_elses_choice_does_not_warn" {
  command = plan

  variables {
    user_reported_settings = { never_report = false }
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1, report_to_mailbox = false, report_to_microsoft = false } }
  }

  assert {
    condition     = msgraph_update_resource.this.body == { isNeverReportEnabledForUsers = false }
    error_message = "Only the setting given should go out."
  }
}

# ---- outputs ------------------------------------------------------------------------------------

run "outputs_hold_all_thirteen_settings" {
  # Applied against the mock, so that Graph's answer to the update exists.
  command = apply

  # The read straight after a PATCH can still give the old value of what was just sent: never_report and
  # report_to_microsoft here. Graph may also leave an address out where it has none.
  override_resource {
    target = msgraph_update_resource.this
    values = {
      output = {
        always_report                     = true
        ask_before_reporting              = false
        custom_messages                   = false
        custom_messages_for_phishing_only = false
        custom_sender                     = false
        never_report                      = true
        notify_after_review               = true
        organization_branding             = false
        report_from_quarantine            = true
        report_to_mailbox                 = true
        report_to_microsoft               = false
        reporting_mailbox                 = "old-soc@example.com"
      }
    }
  }

  assert {
    condition = jsonencode(output.user_reported_settings) == jsonencode({
      always_report                     = true
      ask_before_reporting              = false
      custom_messages                   = false
      custom_messages_for_phishing_only = false
      custom_sender                     = false
      never_report                      = false
      notify_after_review               = true
      organization_branding             = false
      report_from_quarantine            = true
      report_to_mailbox                 = true
      report_to_microsoft               = true
      reporting_mailbox                 = "old-soc@example.com"
      sender_address                    = null
    })
    error_message = "user_reported_settings should hold every setting in the input's names: the two sent as sent, and the rest as Graph returned them."
  }

  assert {
    condition = jsonencode(output.before) == jsonencode({
      always_report                     = true
      ask_before_reporting              = false
      custom_messages                   = false
      custom_messages_for_phishing_only = false
      custom_sender                     = false
      never_report                      = true
      notify_after_review               = true
      organization_branding             = false
      report_from_quarantine            = true
      report_to_mailbox                 = true
      report_to_microsoft               = false
      reporting_mailbox                 = "old-soc@example.com"
      sender_address                    = null
    })
    error_message = "before should hold every setting as the tenant had it."
  }
}

# The tenant now holds what the last run wrote. before must not follow it.
run "before_keeps_the_first_values" {
  command = plan

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 1, never_report = false, report_to_microsoft = true, reporting_mailbox = "somebody-else@example.com" } }
  }

  assert {
    condition     = output.before.never_report == true && output.before.report_to_microsoft == false && output.before.reporting_mailbox == "old-soc@example.com"
    error_message = "before should still hold what the tenant had before the first apply."
  }
}
