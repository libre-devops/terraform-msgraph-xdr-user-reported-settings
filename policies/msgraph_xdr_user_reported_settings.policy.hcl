# What happens to an email that a user reports as suspicious: it has to reach somebody.
# In an HCP Terraform or Terraform Enterprise policy set this checks every msgraph_update_resource in a plan that
# writes the tenant's emailThreatSubmissionPolicies, whichever module or resource block it comes from.
policy {
  required_providers {
    msgraph = {
      source  = "Microsoft/msgraph"
      version = ">= 0.6.0, < 1.0.0"
    }
  }
}

resource_policy "msgraph_update_resource" "user_reports_go_somewhere" {
  enforcement_level = "advisory"

  # Graph takes the address in any case, with a slash in front or not.
  filter = core::startswith(core::lower(core::trimprefix(attrs.url, "/")), "security/threatsubmission/emailthreatsubmissionpolicies")

  locals {
    # A switch that the update leaves out stays as the tenant has it, which the plan does not show.
    not_to_microsoft = core::try(attrs.body.isReportToMicrosoftEnabled == false, false)
    not_to_a_mailbox = core::try(attrs.body.isReportToCustomizedEmailAddressEnabled == false, false)
  }

  enforce {
    condition     = core::alltrue([local.not_to_microsoft, local.not_to_a_mailbox]) == false
    error_message = "Set isReportToMicrosoftEnabled or isReportToCustomizedEmailAddressEnabled to true (report_to_microsoft and report_to_mailbox in the Libre DevOps module), so that an email a user reports reaches somebody. Ignore this if the tenant uses another vendor's report button."
  }
}
