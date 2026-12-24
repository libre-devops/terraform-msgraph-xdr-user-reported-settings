locals {
  policies_url = "security/threatSubmission/emailThreatSubmissionPolicies"

  # Graph keeps one policy per tenant, always under this id.
  policy_url = "${local.policies_url}/DefaultReportSubmissionPolicy"

  # Each setting's name here and in Graph.
  properties = {
    always_report                     = "isAlwaysReportEnabledForUsers"
    ask_before_reporting              = "isAskMeEnabledForUsers"
    custom_messages                   = "isCustomizedMessageEnabled"
    custom_messages_for_phishing_only = "isCustomizedMessageEnabledForPhishing"
    custom_sender                     = "isCustomizedNotificationSenderEnabled"
    never_report                      = "isNeverReportEnabledForUsers"
    notify_after_review               = "isReviewEmailNotificationEnabled"
    organization_branding             = "isOrganizationBrandingEnabled"
    report_from_quarantine            = "isReportFromQuarantineEnabled"
    report_to_mailbox                 = "isReportToCustomizedEmailAddressEnabled"
    report_to_microsoft               = "isReportToMicrosoftEnabled"
    reporting_mailbox                 = "customizedReportRecipientEmailAddress"
    sender_address                    = "customizedNotificationSenderEmailAddress"
  }

  # An email address, or nothing, which means none. The schema uses the same pattern.
  address_pattern = "^([^@\\s]+@[^@\\s]+\\.[^@\\s]+)?$"

  # The settings that are compared with the policy and not sent, unless send_every_setting is true, each
  # with its value in a policy that create_policy makes. On the tenant this was tested on, Graph answered
  # 500 to an empty address, to custom_messages and to custom_sender with no address behind it, and one of
  # those stops the whole PATCH. To the other three it answered 204 and kept the old value. An address that
  # is one has not been tried.
  checked_settings = {
    custom_messages                   = false
    custom_messages_for_phishing_only = false
    custom_sender                     = false
    notify_after_review               = false
    report_from_quarantine            = true
    reporting_mailbox                 = ""
    sender_address                    = ""
  }

  # Only what the caller gives is sent, so Graph leaves the rest as the tenant has it. Whether a setting is
  # given is no secret, and saying so keeps an address that is marked as sensitive from hiding the whole
  # body in the plan.
  sent = {
    for name in keys(local.properties) : name =>
    nonsensitive(var.user_reported_settings[name] != null) && (var.send_every_setting || !contains(keys(local.checked_settings), name))
  }
  body = {
    for name, property in local.properties : property => var.user_reported_settings[name] if local.sent[name]
  }

  # The tenant's settings as this plan reads them, or null when it has no policy. found is read
  # without try, so an answer that is not a list fails the plan. It must not pass for a tenant with no
  # policy, which create_policy would send a POST.
  current = data.msgraph_resource.policy.output.found == 0 ? null : {
    for name in keys(local.properties) : name => try(data.msgraph_resource.policy.output[name], null)
  }

  # The policy as this configuration would leave it: what is given, over what the tenant has. A switch
  # and its address can each come from either.
  after = {
    for name in keys(local.properties) : name =>
    var.user_reported_settings[name] != null ? var.user_reported_settings[name] : try(local.current[name], null)
  }

  # Whether the policy holds each of those settings as it is given. A tenant with no policy is judged by
  # what a new one starts with. An address that is none and one that is "" are the same, and so are two that
  # differ only in letter case.
  held = {
    for name, start in local.checked_settings : name =>
    var.user_reported_settings[name] == null ? true : (
      lower(var.user_reported_settings[name]) == (local.current == null ? lower(start) : try(lower(local.current[name]), start == "" ? "" : "false"))
    )
  }

  # What the guard says about one that the policy does not hold. Microsoft describes no control for two of
  # them on the portal's page, so the message sends nobody there for those.
  not_held = {
    for name in keys(local.checked_settings) : name => join("", [
      local.current == null ? "A new policy starts with" : "The policy has",
      " another value for user_reported_settings.${name}, and the module does not send this setting, because Graph can refuse it, or accept it and keep the old value. Change it here, or leave it out",
      contains(["custom_messages_for_phishing_only", "notify_after_review"], name) ? "" : ", or change it on the User reported settings page in the Defender portal",
      ", then plan again.",
    ])
  }
  how_to_write_an_address = var.send_every_setting ? "Write it as name@example.com, or leave it out." : "Write it as name@example.com, or \"\" for none."

  # The answers that must never be asked for again: the ones that worked, and the 404 for a policy that is gone.
  # Retried, that one stops every plan, and it goes on doing so after the expression has been taken out, because
  # the provider reads the policy with the expression that is in the state. The last line has the names in a
  # policy. The values are left out, because they may not be known yet.
  answers_not_to_retry = <<-TEXT
    GET https://graph.microsoft.com/${var.api_version}/${local.policies_url}
    GET https://graph.microsoft.com/${var.api_version}/${local.policy_url}
    PATCH https://graph.microsoft.com/${var.api_version}/${local.policy_url}
    RESPONSE 200: 200 OK
    RESPONSE 204: 204 No Content
    ERROR CODE UNAVAILABLE
    Response contained no body
    RESPONSE 404: 404 Not Found
    ERROR CODE: ResourceNotFound
    { "error": { "code": "ResourceNotFound", "message": "The requested resource does not exist.", "innerError": { "date": "", "request-id": "", "client-request-id": "" } } }
    ${join(" ", values(local.properties))}
  TEXT
}
