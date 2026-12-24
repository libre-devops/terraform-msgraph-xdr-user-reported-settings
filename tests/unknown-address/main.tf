# Called by defaults.tftest.hcl, for an address that another resource in the same run gives: it is not
# known until the apply.

terraform {
  required_providers {
    msgraph = {
      source  = "Microsoft/msgraph"
      version = ">= 0.6.0, < 1.0.0"
    }
  }
}

variable "address" {
  type = string
}

resource "terraform_data" "mailbox" {
  input = var.address
}

module "user_reported_settings" {
  source = "../.."

  send_every_setting = true

  user_reported_settings = {
    report_to_mailbox = true
    reporting_mailbox = terraform_data.mailbox.output
  }
}

output "before" {
  value = module.user_reported_settings.before
}

output "user_reported_settings" {
  value = module.user_reported_settings.user_reported_settings
}
