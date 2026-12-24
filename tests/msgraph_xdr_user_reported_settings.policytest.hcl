policytest {
  targets = ["msgraph_xdr_user_reported_settings.policy.hcl"]
}

locals {
  url = "security/threatSubmission/emailThreatSubmissionPolicies/DefaultReportSubmissionPolicy"
}

# The module's minimal example: one setting, and the rest as the tenant has it.
resource "msgraph_update_resource" "to_microsoft" {
  attrs = {
    url  = local.url
    body = { isReportToMicrosoftEnabled = true }
  }
}

resource "msgraph_update_resource" "to_a_mailbox_only" {
  attrs = {
    url  = local.url
    body = { isReportToMicrosoftEnabled = false, isReportToCustomizedEmailAddressEnabled = true }
  }
}

resource "msgraph_update_resource" "to_microsoft_only" {
  attrs = {
    url  = local.url
    body = { isReportToMicrosoftEnabled = true, isReportToCustomizedEmailAddressEnabled = false }
  }
}

# The tenant may have the other one on, and the plan does not show it.
resource "msgraph_update_resource" "one_off_and_the_other_left_out" {
  attrs = {
    url  = local.url
    body = { isReportToMicrosoftEnabled = false, isNeverReportEnabledForUsers = false }
  }
}

resource "msgraph_update_resource" "one_off_and_the_other_null" {
  attrs = {
    url  = local.url
    body = { isReportToMicrosoftEnabled = null, isReportToCustomizedEmailAddressEnabled = false }
  }
}

resource "msgraph_update_resource" "nowhere" {
  expect_failure = true
  attrs = {
    url  = local.url
    body = { isReportToMicrosoftEnabled = false, isReportToCustomizedEmailAddressEnabled = false }
  }
}

resource "msgraph_update_resource" "nowhere_with_the_address_written_another_way" {
  expect_failure = true
  attrs = {
    url  = "/Security/ThreatSubmission/EmailThreatSubmissionPolicies/DefaultReportSubmissionPolicy"
    body = { isReportToMicrosoftEnabled = false, isReportToCustomizedEmailAddressEnabled = false }
  }
}

# Other Graph resources are left alone.
resource "msgraph_update_resource" "something_else" {
  attrs = {
    url  = "security/threatSubmission/example"
    body = { isReportToMicrosoftEnabled = false, isReportToCustomizedEmailAddressEnabled = false }
  }
}
