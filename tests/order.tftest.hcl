# What waits for what. -target plans one resource and everything it waits for, so whatever is missing from that
# plan is not waited for.

mock_provider "msgraph" {
  mock_data "msgraph_resource" {
    defaults = {
      output = { found = 1, never_report = true }
    }
  }
}

# Graph can take a change that Terraform loses, so the old settings are recorded first.
run "before_is_recorded_ahead_of_the_change" {
  command = plan

  plan_options {
    target = [msgraph_update_resource.this]
  }

  variables {
    user_reported_settings = { never_report = false }
  }

  assert {
    condition     = output.before.never_report
    error_message = "The change should wait for before."
  }
}

run "the_change_waits_for_the_checks" {
  command = plan

  plan_options {
    target = [msgraph_update_resource.this]
  }

  variables {
    user_reported_settings = { custom_sender = true, never_report = false }
  }

  expect_failures = [terraform_data.guard]
}

run "the_create_waits_for_the_checks" {
  command = plan

  plan_options {
    target = [msgraph_resource_action.create_policy]
  }

  variables {
    create_policy          = true
    user_reported_settings = { custom_sender = true, report_to_microsoft = true }
  }

  expect_failures = [terraform_data.guard]
}
