# What the README gives a caller for a test of their own configuration, used here on an example.

mock_provider "msgraph" {
  mock_data "msgraph_resource" {
    defaults = {
      output = { found = 1, reporting_mailbox = "soc@example.com" }
    }
  }
}

run "plan" {
  command = plan

  module {
    source = "./examples/minimal"
  }

  assert {
    condition     = output.user_reported_settings.report_to_microsoft
    error_message = "Reported emails should go to Microsoft."
  }
}
