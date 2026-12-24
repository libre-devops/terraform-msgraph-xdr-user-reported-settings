# create_policy from the first apply to the next plan, in a file of its own because the runs in one file
# share their state.

mock_provider "msgraph" {}

# The tenant after the first apply: it has the policy now.
override_data {
  target = data.msgraph_resource.policy
  values = { output = { found = 1, never_report = false, report_to_microsoft = true } }
}

variables {
  user_reported_settings = {
    report_to_microsoft = true
    never_report        = false
  }
}

# Applied, then planned again with everything different that could make the provider run the step a
# second time: the policy is there now, and a setting, a timeout and the retries have changed.
run "create_policy_creates" {
  command = apply

  variables {
    create_policy = true
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 0 } }
  }

  # What Graph gave the new policy, read back after the PATCH.
  override_resource {
    target = msgraph_update_resource.this
    values = { output = { always_report = true, never_report = true } }
  }

  assert {
    condition     = msgraph_resource_action.create_policy[0].method == "POST" && output.before == null
    error_message = "A tenant with no policy should get a POST, and nothing to go back to."
  }

  assert {
    condition     = output.user_reported_settings.always_report && !output.user_reported_settings.never_report
    error_message = "The output should show what the new policy started with, and what was sent before what was read back."
  }
}

run "create_policy_never_runs_again" {
  command = plan

  variables {
    create_policy             = true
    retry_error_message_regex = ["temporarily unavailable"]
    timeouts                  = { create = "1m", delete = "2m" }
    user_reported_settings    = { report_to_microsoft = true, never_report = true }
  }

  assert {
    condition     = msgraph_resource_action.create_policy[0].method == "POST" && msgraph_resource_action.create_policy[0].body == { isNeverReportEnabledForUsers = false, isReportToMicrosoftEnabled = true } && msgraph_resource_action.create_policy[0].timeouts.create == "5m"
    error_message = "Nothing about the create should change once it has run: the provider sends the POST again for any difference."
  }

  assert {
    condition     = msgraph_update_resource.this.body == { isNeverReportEnabledForUsers = true, isReportToMicrosoftEnabled = true }
    error_message = "The changed setting should go out in the PATCH."
  }

  assert {
    condition     = output.before == null
    error_message = "before should stay null: this module made the policy."
  }
}

run "a_policy_deleted_later_fails_the_plan" {
  command = plan

  variables {
    create_policy = true
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 0 } }
  }

  expect_failures = [msgraph_update_resource.this]
}

# A first apply that got as far as the create and no further, as with -target. The next plan finds a policy, and
# it is the one that this module made.
run "a_first_apply_that_ended_after_the_create" {
  command   = apply
  state_key = "stopped"

  plan_options {
    target = [msgraph_resource_action.create_policy]
  }

  variables {
    create_policy = true
  }

  override_data {
    target = data.msgraph_resource.policy
    values = { output = { found = 0 } }
  }
}

run "before_stays_null_after_that" {
  command   = plan
  state_key = "stopped"

  variables {
    create_policy = true
  }

  assert {
    condition     = output.before == null
    error_message = "before should be null: there was no policy to go back to."
  }
}
