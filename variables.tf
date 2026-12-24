variable "api_version" {
  description = <<DESC
Microsoft Graph API version for every call. The user-reported settings are beta only, so the default
is beta; move to v1.0 when Microsoft promotes the API.
DESC
  type        = string
  default     = "beta"
  nullable    = false

  validation {
    condition     = contains(["beta", "v1.0"], var.api_version)
    error_message = "api_version must be beta or v1.0."
  }
}

variable "create_policy" {
  description = <<DESC
Create the policy when the tenant has none, with one POST before the settings are written. It needs
report_to_microsoft, which Graph requires to create a policy. Once the POST has worked it is never sent
again, whatever changes later, and a tenant that already has a policy gets no POST at all, so this can stay
on. The plan decides which it is, so do not keep a saved plan for long. With false, a tenant that has no
policy fails the plan.
DESC
  type        = bool
  default     = false
  nullable    = false
}

variable "ignore_missing_property" {
  description = <<DESC
Whether a property this module sends, and Graph returns empty or leaves out, counts as unchanged. A
setting that is false here counts as unchanged either way. Set true if Graph leaves out something it was
sent, which with false shows a change on every plan.
DESC
  type        = bool
  default     = false
  nullable    = false
}

variable "retry_error_message_regex" {
  description = <<DESC
Regular expressions for answers from Graph to retry on, beyond the errors the provider always retries
(408, 429 and 5xx). Null or an empty list retries only those. The provider tests them against every answer, one
that worked included, with its address and body, so match the words of one error. A 404 cannot be one: it is how
Graph says that the policy is gone. The POST of create_policy is never retried on these.
DESC
  type        = list(string)
  default     = null

  validation {
    # regexall fails on a null and on something that is not a regular expression. (?m) because the text holds
    # several answers, and ^ has to match where each of them starts.
    condition = alltrue([
      for expression in coalesce(var.retry_error_message_regex, []) : try(length(regexall("(?m)${expression}", local.answers_not_to_retry)) == 0, false)
    ])
    error_message = "One of retry_error_message_regex is not a regular expression, or also matches an answer that worked or a 404, which is how Graph says that the policy is gone. The provider would then send that call again until its timeout. Match the words of one error, such as \"temporarily unavailable\"."
  }
}

variable "send_every_setting" {
  description = <<DESC
Send all thirteen settings to Graph. With false, six are sent: report_to_microsoft, report_to_mailbox,
ask_before_reporting, always_report, never_report and organization_branding. The other seven are only
compared with what the policy holds, and the plan fails when one differs. That is the default because, on
the tenant this was tested on, Graph refused some of those with a 500, which stops the whole update, and
answered that it had changed the others when it had not. With true, every setting given is sent, as
Microsoft's reference pages describe.
DESC
  type        = bool
  default     = false
  nullable    = false
}

variable "timeouts" {
  description = <<DESC
Timeouts for reading and writing the policy, as Go durations such as 5m. Unset keys use the
provider's defaults, except that create and update use 5m, not 30m: when Graph refuses a setting with a
500, the provider sends the same PATCH again until the timeout. A plan reads the policy with the read
timeout of the last apply too: if that proves too short, set a longer one and run
terraform apply -refresh=false once.
DESC
  type = object({
    create = optional(string, "5m")
    delete = optional(string)
    read   = optional(string)
    update = optional(string, "5m")
  })
  default  = {}
  nullable = false
}

variable "user_reported_settings" {
  description = <<DESC
What happens when a user reports an email. A setting left null is left as the tenant has it, so give
only the ones to manage, and at least one that is sent.

Sent to Graph:

- report_to_microsoft: send reported emails to Microsoft for analysis.
- report_to_mailbox: send reported emails to the reporting mailbox. With both off, users lose Microsoft's Report
  button.
- ask_before_reporting: users can confirm in a popup before they report.
- always_report: users can report straight away, without a confirmation popup.
- never_report: users can move the message to another folder without reporting it.
- organization_branding: put the organisation's logo in the emails to users.

Only compared with the policy, unless send_every_setting is true. The plan fails when the policy has another
value:

- report_from_quarantine: users can report from the quarantine page.
- notify_after_review: email the user who reported a message once an admin has reviewed it.
- custom_messages: customise the emails that tell users whether a message was phishing, spam or junk.
- custom_messages_for_phishing_only: use the customised messages only for an email reported as phishing.
- custom_sender: send the emails to users from the custom sender.
- reporting_mailbox: the address that receives emails reported as phishing, junk or not junk. "" means none.
- sender_address: the address of the custom sender. "" means none.
DESC
  type = object({
    always_report                     = optional(bool)
    ask_before_reporting              = optional(bool)
    custom_messages                   = optional(bool)
    custom_messages_for_phishing_only = optional(bool)
    custom_sender                     = optional(bool)
    never_report                      = optional(bool)
    notify_after_review               = optional(bool)
    organization_branding             = optional(bool)
    report_from_quarantine            = optional(bool)
    report_to_mailbox                 = optional(bool)
    report_to_microsoft               = optional(bool)
    reporting_mailbox                 = optional(string)
    sender_address                    = optional(string)
  })
  nullable = false
}
