# check blocks run after every plan and apply and warn, without blocking, about settings that work
# but are probably not what was meant. The hard rules are in the guard in main.tf.

# An address has no effect while its switch is off. The switch may be the tenant's own.
check "addresses_are_used" {
  assert {
    condition     = local.after.report_to_mailbox == true || try(length(var.user_reported_settings.reporting_mailbox), 0) == 0
    error_message = "user_reported_settings.reporting_mailbox is given, but report_to_mailbox is off, so no report goes to it. Set report_to_mailbox = true, or leave reporting_mailbox out."
  }

  assert {
    condition     = local.after.custom_sender == true || try(length(var.user_reported_settings.sender_address), 0) == 0
    error_message = "user_reported_settings.sender_address is given, but custom_sender is off, so no email comes from it. ${var.send_every_setting ? "Set custom_sender = true" : "Turn the custom sender on, on the User reported settings page in the Defender portal"}, or leave sender_address out."
  }
}

# With no mailbox named, Microsoft sends the reports to the global administrator's. A tenant starts out
# that way, but it is seldom the mailbox that somebody who turns this on has in mind. This looks at the
# policy and not at an address that is to be sent: one made in the same run is not known yet, and a check
# that cannot be decided fails a caller's plan-only terraform test.
check "a_mailbox_is_named" {
  assert {
    condition     = var.user_reported_settings.report_to_mailbox != true || var.send_every_setting || try(length(local.current.reporting_mailbox), 0) > 0
    error_message = "report_to_mailbox is on and the policy names no mailbox. Unless a report submission rule in Exchange Online names one, the reports go to the global administrator's mailbox. Name another on the User reported settings page in the Defender portal."
  }
}

# Both destinations off is allowed. It is how reporting in Outlook is turned off, which is more than somebody
# may expect who only wants no reports for a while, and it is normal in a tenant that uses another vendor's
# report button, which Graph does not show. It warns when this configuration turns one of them off, whoever
# turned the other off.
check "reports_go_somewhere" {
  assert {
    condition = !(
      (var.user_reported_settings.report_to_microsoft == false || var.user_reported_settings.report_to_mailbox == false) &&
      local.after.report_to_microsoft != true && local.after.report_to_mailbox != true
    )
    error_message = "report_to_microsoft and report_to_mailbox would both be off. Unless the tenant uses another vendor's report button, that turns off reporting in Outlook, and users lose Microsoft's Report button. Set one of them to true if they should keep it."
  }
}
