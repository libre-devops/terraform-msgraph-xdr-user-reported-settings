<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Terraform MSGraph XDR User Reported Settings

What happens when a user reports an email, **as code**: where the report goes, what the user is asked,
and what the user is told. Most of these settings are on the Defender portal's User reported settings page.
The module manages them through the Microsoft Graph beta
[`emailThreatSubmissionPolicy`](https://learn.microsoft.com/en-us/graph/api/resources/security-emailthreatsubmissionpolicy?view=graph-rest-beta)
API with the [Microsoft/msgraph](https://registry.terraform.io/providers/Microsoft/msgraph/latest)
provider.

[![CI](https://github.com/libre-devops/terraform-msgraph-xdr-user-reported-settings/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-msgraph-xdr-user-reported-settings/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-msgraph-xdr-user-reported-settings?sort=semver&label=release)](https://github.com/libre-devops/terraform-msgraph-xdr-user-reported-settings/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-msgraph-xdr-user-reported-settings)](./LICENSE)

---

## Overview

A user can report a suspicious email from Outlook or from quarantine. One policy in the tenant decides
whether the report goes to Microsoft, to a mailbox of your own or to both, what the user can choose first, and
which emails the user gets back. This module manages only the settings you give it, and leaves every other one
as the tenant has it.

The policy has thirteen settings, and Graph does not change them all. The module sends six. It compares the
other seven with the policy, and the plan fails when they differ. See
[What is sent, and what is checked](#what-is-sent-and-what-is-checked).

The portal's page also has settings that Graph does not offer: the choice of report button, the success message,
the text of messages, and the automatic results emails.

The policy belongs to the tenant. The module changes it and never deletes it, and destroying the module leaves
every setting as it is. The `before` output holds the settings from before the first apply, for putting them
back.

## Usage

The input is one plain Terraform object. Keeping it in YAML and passing it in with `yamldecode` makes
it easier to read and review, lets a schema check it in the editor and in CI, and lets people who do
not know Terraform change it. The YAML uses the module's own input names, so it goes straight in.

```yaml
# settings/user-reported.yaml
# yaml-language-server: $schema=https://raw.githubusercontent.com/libre-devops/terraform-msgraph-xdr-user-reported-settings/main/schema/user-reported-settings.schema.json
report_to_microsoft: true
report_to_mailbox: true # the mailbox itself is set in the Defender portal
ask_before_reporting: true
never_report: false
```

```hcl
terraform {
  required_providers {
    msgraph = {
      source  = "Microsoft/msgraph"
      version = ">= 0.6.0, < 1.0.0"
    }
  }
}

module "user_reported_settings" {
  source  = "libre-devops/xdr-user-reported-settings/msgraph"
  version = "~> 1.0"

  user_reported_settings = yamldecode(file("${path.module}/settings/user-reported.yaml"))
}

# Terraform shows an output only when the root module has it. This one holds the settings to go back to.
output "before" {
  value = module.user_reported_settings.before
}

# All thirteen settings. A change somebody makes in the portal to one not given here shows in this output only.
output "user_reported_settings" {
  value = module.user_reported_settings.user_reported_settings
}
```

The module and its outputs in Terraform alone:

```hcl
module "user_reported_settings" {
  source  = "libre-devops/xdr-user-reported-settings/msgraph"
  version = "~> 1.0"

  user_reported_settings = {
    report_to_microsoft  = true
    report_to_mailbox    = true # the mailbox itself is set in the Defender portal
    ask_before_reporting = true
    never_report         = false
  }
}

output "before" {
  value = module.user_reported_settings.before
}

output "user_reported_settings" {
  value = module.user_reported_settings.user_reported_settings
}
```

Terraform drops a key it does not know without a word, in HCL as well as in YAML. A misspelt `never_report`
leaves that setting as the tenant has it. [The schema](#checking-the-yaml-before-terraform) finds it in YAML, and
nothing finds it in HCL.

The first plan counts the policy as something to add. **To see what will change for users, compare `before` with
`user_reported_settings` under `Changes to Outputs`.** If the first apply fails, the next plan does not list them
again: compare `terraform output before` with `body` in that plan.

Every setting is optional. These six are sent:

| Setting | What it does | Graph property | In a policy made by `create_policy` |
| ------- | ------------ | -------------- | ----------------------------------- |
| `report_to_microsoft` (1) | Sends reported emails to Microsoft for analysis | `isReportToMicrosoftEnabled` | Has to be given |
| `report_to_mailbox` (1) | Sends reported emails to the reporting mailbox | `isReportToCustomizedEmailAddressEnabled` | `false` |
| `ask_before_reporting` | Users can confirm in a popup before they report | `isAskMeEnabledForUsers` | `true` |
| `always_report` | Users can report straight away, without a confirmation popup | `isAlwaysReportEnabledForUsers` | `true` |
| `never_report` | Users can move the message to another folder without reporting it | `isNeverReportEnabledForUsers` | `true` |
| `organization_branding` | Puts the organisation's logo in the emails to users. [Upload the logo](https://learn.microsoft.com/en-us/microsoft-365/admin/setup/customize-your-organization-theme) first | `isOrganizationBrandingEnabled` | `false` |

(1) With both off, reporting in Outlook is turned off, and users lose Microsoft's Report button. A tenant with
another vendor's report button is different: see [Before you use it](#before-you-use-it).

These seven are compared with the policy when they are given here, and not sent:

| Setting | What it does | Graph property | In a policy made by `create_policy` |
| ------- | ------------ | -------------- | ----------------------------------- |
| `report_from_quarantine` | Users can report from the quarantine page | `isReportFromQuarantineEnabled` | `true` |
| `notify_after_review` | Emails the user who reported a message once an admin has reviewed it | `isReviewEmailNotificationEnabled` | `false` |
| `custom_messages` | Customises the emails that tell users whether a message was phishing, spam or junk | `isCustomizedMessageEnabled` | `false` |
| `custom_messages_for_phishing_only` | Uses the customised messages only for an email reported as phishing | `isCustomizedMessageEnabledForPhishing` | `false` |
| `custom_sender` | Sends the emails to users from the custom sender | `isCustomizedNotificationSenderEnabled` | `false` |
| `reporting_mailbox` | The address that receives emails reported as phishing, junk or not junk. `""` means none | `customizedReportRecipientEmailAddress` | `null` |
| `sender_address` | The address of the custom sender. `""` means none | `customizedNotificationSenderEmailAddress` | `null` |

What the module calls, and when:

| When | Graph call |
| ---- | ---------- |
| Every plan | `GET security/threatSubmission/emailThreatSubmissionPolicies` and, after the first apply, `GET` on the policy itself |
| The first apply, and a later one that puts a setting back, or that changes a setting that is sent, `timeouts`, `retry_error_message_regex`, `ignore_missing_property` or `api_version` | One `PATCH` on `emailThreatSubmissionPolicies/DefaultReportSubmissionPolicy` with all the settings given here that are sent, and a `GET` after it |
| The first apply with `create_policy`, in a tenant that has no policy | One `POST` to `emailThreatSubmissionPolicies`, before the `PATCH` |
| Destroy | Nothing is written |

## What is sent, and what is checked

All thirteen are [documented](https://learn.microsoft.com/en-us/graph/api/security-emailthreatsubmissionpolicy-update?view=graph-rest-beta)
as settings that can be changed. The tenant this was tested on was sent twelve of them, and answered like this:

| Setting | Graph's answer | What the policy then held |
| ------- | -------------- | ------------------------- |
| `report_to_microsoft`, `ask_before_reporting`, `always_report`, `never_report`, `organization_branding` | `204` | The new value, after 1 to 12 seconds |
| `report_from_quarantine`, `notify_after_review`, `custom_messages_for_phishing_only` | `204` | The old value |
| `custom_messages`, turned on | `500` | The old value |
| `custom_sender`, turned on in a policy with no address for it | `500` | The old value |
| `reporting_mailbox` or `sender_address`, set to `""` | `500` | The old value |

One setting that Graph answers `500` to stops the whole update: no other setting in it is changed either.

So the module sends the five that work, and `report_to_mailbox`, which was not tried. It only compares the other
seven. This is where each setting is in the portal:

| Setting | On the User reported settings page in the Defender portal |
| ------- | --------------------------------------------------------- |
| `report_to_microsoft`, `report_to_mailbox` | Reported item destinations: **Send reported items to** |
| `ask_before_reporting` | Outlook: **Ask the user to confirm before reporting** |
| `organization_branding` | Customize sender and branding: **Replace the Microsoft logo with my organization's logo across all reporting experiences** |
| `always_report`, `never_report` | No control that matches |
| `report_from_quarantine` | Report from quarantine: **Allow reporting for quarantined items** |
| `reporting_mailbox` | Reported item destinations: **Add an Exchange Online mailbox to Send reported items to** |
| `custom_sender`, `sender_address` | Customize sender and branding: **Specify a Microsoft 365 mailbox to use as the From address of email notifications** |
| `custom_messages` | Results email: **Customize results email** |
| `notify_after_review` | No control that matches. In Exchange Online PowerShell: `Set-ReportSubmissionPolicy -Identity DefaultReportSubmissionPolicy -EnableUserEmailNotification $true` |
| `custom_messages_for_phishing_only` | No control that matches, so leave it out |

| In the configuration | What happens |
| -------------------- | ------------ |
| One of the seven, as the policy has it | The plan passes, and the setting is not sent |
| One of the seven, and the policy has something else | The plan fails, names the setting and says what you can do |
| None of the seven | They are neither compared nor sent |

Letter case makes no difference to an address.

`send_every_setting = true` sends every setting given, for a tenant where Graph does better. Try one setting at a
time. One that Graph accepts and does not change shows as a change on every later plan, while the
`user_reported_settings` output shows the value sent. One that it answers `500` to makes the provider repeat the
update until the timeout, so the apply waits for five minutes and fails with `context deadline exceeded`.
`custom_messages = true` is one of those, and the plan lets it through.

## Left out means left alone

A setting left out, or null, is not sent, so it stays as the tenant has it:

- Taking a setting out of the configuration leaves it as it is.
- One of the six that are sent, given here and changed in the portal, is put back by the next apply.
- One of the other seven, given here and changed in the portal, fails the next plan. Nothing else is applied until
  the two agree, or the setting is left out.
- A setting not given here and changed in the portal shows in the next plan as a change to the
  `user_reported_settings` output, when the root module has that output. Applying that records the new value and
  sends nothing.

## A tenant with no policy

A tenant may have no policy for user-reported emails yet. The plan then fails and names two ways to get one. They
start with different values:

| Way | What the policy starts with |
| --- | --------------------------- |
| Open the [User reported settings page](https://security.microsoft.com/securitysettings/userSubmission) once. It does not have to be saved | The portal's defaults: reports go to Microsoft and to a mailbox, and users are not asked to confirm |
| Set `create_policy = true` | The values in the tables above, with the settings given here in their place. Give every one that matters to you |

With `create_policy`, the first apply creates the policy with the settings you give from the first table. Leave the
other seven out, or give them the values in the second table. Once the `POST` has worked it is not sent again,
whatever changes later, and a tenant that already has a policy gets a read instead, so the input can stay on.

The first plan shows which it will be, as `method = "POST"` or `method = "GET"`. Apply a saved plan soon: if it
says `POST`, that is what goes out, even when somebody has made a policy since. If somebody deletes the policy
later, the plan fails and says how to go on.

## Putting settings back

`before` holds all thirteen settings as the plan of the first apply read them, even if that apply failed. Later
applies leave it alone. A change made in the portal after a saved plan is not in `before`, nor in
`user_reported_settings`. Destroy removes both with the rest of the state, so save `before` first:

```bash
terraform output -json before > before.json
```

In Windows PowerShell 5.1, use `terraform output -json before | Set-Content -Encoding ascii before.json`. There, `>`
writes UTF-16, which Terraform cannot read.

To put one setting back, give it its old value and apply. To put several back, name every one that this
configuration has changed, also one that it no longer gives. The others stay as they are:

```hcl
  user_reported_settings = {
    for name in ["report_to_microsoft", "never_report"] : name => jsondecode(file("${path.module}/before.json"))[name]
  }
```

To put back every setting there is, give the module the whole file:

```hcl
  user_reported_settings = jsondecode(file("${path.module}/before.json"))
```

- That sends all six, so it also undoes what anybody else has changed in them since.
- If one of the other seven has changed since, the plan fails and names it. Take it out of the file, or change it
  back in the portal. A `null` in the file is not compared.
- With `send_every_setting`, take an empty address out of the file.
- [Wait a minute](#before-you-use-it) after a change before you put it back, and plan once more before you destroy.
- In a tenant that had no policy, `before` is null, and `terraform output` does not list it. If the first apply was
  stopped, or lost Graph's answer, while it was creating the policy, `before` holds the new policy instead.
- If the first apply failed and was signed in to the wrong tenant, `before` holds that tenant's settings. Record it
  again with the next one: `terraform apply -replace=module.user_reported_settings.terraform_data.before`.

## What the plan refuses

All problems are reported together:

- one of the seven settings that are only checked, when the policy has another value, unless
  `send_every_setting` is true
- a `reporting_mailbox` or `sender_address` that is not an email address. `""` is allowed, and means none
- nothing to send: no setting at all, or only ones that are checked
- a tenant with no policy, unless `create_policy` is true
- `create_policy` without `report_to_microsoft` in a tenant with no policy, because Graph needs it to create one
- with `send_every_setting`, two things that Graph is known to answer `500` to: an empty address, and
  `custom_sender` with no address in the configuration or in the policy

A `retry_error_message_regex` is checked before all of those. It must not match an answer that worked: not its address,
its status, or the name of a setting in Graph. Nor may it match a 404, which is how Graph says that the policy is gone.
One that matches an email address of yours still passes, and repeats the call until its timeout.

It warns, without failing, when:

- `report_to_mailbox` is true and the policy names no mailbox, because Microsoft then uses the global
  administrator's. With `send_every_setting` there is no such warning
- an address is given whose switch would be off, so that nothing uses it
- this configuration turns off the last place that reports go to, which turns off reporting in Outlook

## Checking the YAML before Terraform

[`schema/user-reported-settings.schema.json`](./schema/user-reported-settings.schema.json) refuses a misspelt key
and a wrong value, in the editor and in CI. `terraform init` puts it in the module's folder. With
[ldo](https://github.com/libre-devops/ldo-cli):

```bash
ldo yaml check settings/ --strict --schema .terraform/modules/user_reported_settings/schema/user-reported-settings.schema.json
```

With [LibreDevOpsHelpers](https://www.powershellgallery.com/packages/LibreDevOpsHelpers):

```powershell
$schema = './.terraform/modules/user_reported_settings/schema/user-reported-settings.schema.json'
if (-not (Test-LdoYaml -Path ./settings -SchemaPath $schema -Strict -Quiet)) { throw 'The YAML does not match the schema.' }
```

`-Quiet` answers true or false. Without it `Test-LdoYaml` lists the problems, and a pipeline step still passes.

Both tools report a setting that is in one file twice, where Terraform uses the last one without a word. A file cannot
show what the tenant's policy holds. The plan checks that.

In this repository, `just yaml` runs both over the examples, as CI does on Linux and Windows.

## Testing a configuration that uses this module

`terraform test` can plan your configuration without a tenant. The mocked provider has to answer the module's read
of the policy:

```hcl
# tests/settings.tftest.hcl
mock_provider "msgraph" {
  mock_data "msgraph_resource" {
    defaults = {
      output = { found = 1, reporting_mailbox = "soc@example.com" }
    }
  }
}

run "plan" {
  command = plan
}
```

- **Name `Microsoft/msgraph` in `required_providers`**, as under [Usage](#usage), and also in any helper module that a
  test runs. Without it the mock does not apply, and the helper module calls Graph with your own sign-in.
- **Mock every other provider too**, with `mock_provider "azurerm" {}` for example. One that is not mocked signs in.
- **Write `command = plan` in each `run` block.** The default is `apply`.
- **`found = 1`** is a tenant that has a policy, and `found = 0` one that has none. Add any of the seven checked
  settings that your configuration gives, under the names used here.
- **A warning fails a test**, and a test cannot expect one from inside a module. So with `report_to_mailbox = true` the
  answer has to name a `reporting_mailbox`, and with `found = 0` that switch has to be left out. When another resource
  makes an address in the same run, turn its switch on in the configuration or in the answer.

## Before you use it

- **It changes the whole tenant.** There is one policy for every user. Call the module once per tenant:
  two configurations that give the same setting would keep undoing each other.
- **With no mailbox named, reports go to the [global administrator's](https://learn.microsoft.com/en-us/defender-office-365/submissions-user-reported-messages-custom-mailbox).**
  A tenant starts out that way: reports go to Microsoft and to a mailbox, and the policy names none.
- **Reports to your mailbox only.** `notify_after_review` [has to be on](https://learn.microsoft.com/en-us/defender-office-365/submissions-user-reported-messages-custom-mailbox)
  when `report_to_microsoft` is off, and Graph does not turn it on. [What is sent, and what is checked](#what-is-sent-and-what-is-checked)
  has the PowerShell command.
- **Another vendor's report button.** In a tenant that uses one, both destinations [can be off](https://learn.microsoft.com/en-us/defender-office-365/submissions-user-reported-messages-custom-mailbox)
  although reports go to your mailbox. Graph does not show which button is in use, so look at the portal's page first.
  In such a tenant leave `report_to_mailbox` out. `report_to_microsoft` also gives Microsoft the content of the reported
  emails.
- **The policy's mailbox may not be the one that gets the reports.** A separate report submission rule decides
  that, and Graph does not show it. The portal keeps the two the same, and Exchange Online PowerShell does not.
  `Get-ReportSubmissionRule` shows the rule.
- **Wait a minute before you plan again, put a setting back or destroy.** For some seconds after a change Graph can
  still give the old value: up to 12 seconds were seen. A plan in that time can show a change that is not there.
  It can also miss one: put a setting back too soon, and the plan finds the old value still there, sends nothing
  and reports success.
- **An apply can take more than a minute.** Most take a few seconds. Let a slow one finish: Graph can make a change
  that Terraform has stopped waiting for.
- **Destroy leaves the settings.** It reads the policy and changes nothing, so every setting stays as it is in the
  tenant. To undo a change, [put the setting back](#putting-settings-back) and apply before you destroy.
- **Give the module a value of another resource, not `depends_on`.** While anything in `depends_on` has a change to
  make, Terraform reads the policy only during the apply. The plan then checks nothing against the policy, and shows
  the settings that are not sent as `(known after apply)`: a resource that uses one may be replaced, and a `count`
  fails.
- **A plan prints the two addresses.** They are in both outputs and in the state, so keep the pipeline's log
  as private as the addresses. Marking the one you give as sensitive does not hide the one that the policy holds.
- **Beta.** The API is only in Graph beta, for the global service, and may change without notice. See
  [what the beta API does](#what-the-beta-api-does).
- **Licence.** None is named for this API.
- **Run it as a service principal.** It needs the Microsoft Graph application permission
  `ThreatSubmissionPolicy.ReadWrite.All`, with admin consent. The provider signs in from the `ARM_*` environment
  variables, or as the service principal that the Azure CLI is signed in as. That identity can change where every
  user's reports go, so protect its pipeline as you would an administrator's account.
- **A plan that works does not show that the identity may change the policy.** A plan only reads, and
  [`ThreatSubmission.Read.All`](https://learn.microsoft.com/en-us/graph/api/security-emailthreatsubmissionpolicy-get?view=graph-rest-beta#permissions)
  should be enough for that.

## What the beta API does

The answers to `PATCH` were seen on one tenant in December 2026. The rest is as
[documented](https://learn.microsoft.com/en-us/graph/api/resources/security-emailthreatsubmissionpolicy?view=graph-rest-beta).

| What Graph does | What it means here |
| --------------- | ------------------ |
| `PATCH` changes only the properties it carries | Of the settings given, the six that are sent change. The rest of the policy stays as it is |
| `PATCH` answers `204` to some settings and keeps the old value, and `500` to others | [Seven settings are checked and not sent](#what-is-sent-and-what-is-checked). `create` and `update` time out after 5 minutes, where the provider would repeat a `500` for 30 |
| A change shows 1 to 12 seconds after the `204`, and for some seconds more a read can still give the old value | The `user_reported_settings` output shows the value sent for a setting that is sent, and not the one read back |
| There is one policy per tenant, always with the id `DefaultReportSubmissionPolicy` | The module has one input object, and no name or id to choose |
| `POST` creates the policy, and must carry `isReportToMicrosoftEnabled` | `create_policy` needs `report_to_microsoft` |
| `DELETE` removes the policy, with everything other people have set in it | The module never sends it |
| No property holds the text of a customised message | `custom_messages` says whether the customised messages are on, and nothing here sets their text |

Not tested on a live tenant yet:

- `create_policy`: whether Graph lists nothing for a tenant with no policy, whether a `PATCH` alone would
  create one, and whether the `PATCH` finds the policy straight after the `POST`. If it does not, the
  apply fails with a `404`, and applying again carries on without a second `POST`.
- Whether a policy made by `create_policy` has `report_from_quarantine` on. Both values are documented.
- Turning `report_to_mailbox` on or off. The tenant had it on, and it stayed on.
- An address other than an empty one. Graph may accept it.
- The seven settings on a tenant that has a reporting mailbox, a custom sender or customised messages.
- Which control on the portal's page, and which PowerShell parameter, is which setting. They were matched by their
  descriptions.
- A tenant that uses another vendor's report button.
- What users see in Outlook for each combination of `ask_before_reporting`, `always_report` and `never_report`.
- Which licence or Defender role the API needs.

## Examples

- [`examples/minimal`](./examples/minimal): one YAML file with one setting, which sends reported emails
  to Microsoft.
- [`examples/complete`](./examples/complete): five switches that are sent and one that is checked in YAML, the two
  addresses as optional input variables, and how to put the old settings back.

## Terraform policy

[`policies`](./policies) holds [Terraform policies](https://developer.hashicorp.com/terraform/policy) for
the resources this module manages. In an HCP Terraform or Terraform Enterprise policy set they check
every plan, whichever module or resource block a resource comes from.

| Policy | Resource | What it asks for |
|--------|----------|------------------|
| `user_reports_go_somewhere` | `msgraph_update_resource` | Set `isReportToMicrosoftEnabled` or `isReportToCustomizedEmailAddressEnabled` to true (`report_to_microsoft` and `report_to_mailbox` in the Libre DevOps module), so that an email a user reports reaches somebody. Ignore this if the tenant uses another vendor's report button. |

They warn and never stop a run, and the module works the same without them. To use them, copy the
folder at a release tag into the repository behind your policy set, and raise `enforcement_level` on
the ones that should stop a run. They need Terraform 1.17 or later. `just policy` checks them with
[`tfpolicy`](https://developer.hashicorp.com/terraform/policy/install), and the
[Terraform policy standards](https://libredevops.org/docs/documents/terraform-policy-standards) say how
they are written.

## Developing

Local work needs **PowerShell 7+** and **[`just`](https://github.com/casey/just)**, because the recipes
wrap the [LibreDevOpsHelpers](https://www.powershellgallery.com/packages/LibreDevOpsHelpers)
PowerShell module (the same engine the `libre-devops/terraform-azure` action runs in CI). Install
just with `brew install just` or `uv tool install rust-just`.

Run `just` to list recipes: `just update-ldo-pwsh` (install or force-update LibreDevOpsHelpers from
PSGallery), `just validate`, `just scan` (Trivy only), `just pwsh-analyze` (PSScriptAnalyzer only),
`just schema-coverage` (every provider argument and block exposed; needs uv), `just plan`,
`just apply <example>`, `just destroy <example>`, `just test`, `just yaml` (the YAML files against the
schema; needs uv), `just policy` (the Terraform policies and their tests; needs tfpolicy), and
`just docs`. Releasing is also `just`: `just increment-release [patch|minor|major]` bumps, tags, and
publishes a GitHub release, and the Terraform Registry picks up the tag.

CI runs the offline checks only, because an apply changes the tenant's one policy and a destroy does not
put it back. The same goes for `just apply`: save the `before` output before `just destroy`.

## Security scan exceptions

This module is scanned with [Trivy](https://github.com/aquasecurity/trivy); HIGH and CRITICAL
findings fail the build. Any waiver is a deliberate, reviewed decision, never a way to quiet a
finding that should be fixed. Waivers live in [`.trivyignore.yaml`](./.trivyignore.yaml) (the
machine-applied source of truth, passed to Trivy with `--ignorefile`) and are mirrored in the table
below so the reason is auditable.

| Trivy ID | Resource | Finding | Justification |
|----------|----------|---------|---------------|
| _None_   |          |         |               |

To add an exception: add an entry to `.trivyignore.yaml` (`id`, optional `paths` to scope it, and a
`statement` recording why), then add a matching row here. Both the file and this table are reviewed
in the pull request.

## Reference

The Requirements, Providers, Inputs, Outputs, and Resources below are generated by `terraform-docs`.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.17.0, < 2.0.0 |
| <a name="requirement_msgraph"></a> [msgraph](#requirement\_msgraph) | >= 0.6.0, < 1.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_msgraph"></a> [msgraph](#provider\_msgraph) | >= 0.6.0, < 1.0.0 |
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [msgraph_resource_action.create_policy](https://registry.terraform.io/providers/Microsoft/msgraph/latest/docs/resources/resource_action) | resource |
| [msgraph_update_resource.this](https://registry.terraform.io/providers/Microsoft/msgraph/latest/docs/resources/update_resource) | resource |
| [terraform_data.before](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [terraform_data.guard](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [msgraph_resource.policy](https://registry.terraform.io/providers/Microsoft/msgraph/latest/docs/data-sources/resource) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_api_version"></a> [api\_version](#input\_api\_version) | Microsoft Graph API version for every call. The user-reported settings are beta only, so the default<br/>is beta; move to v1.0 when Microsoft promotes the API. | `string` | `"beta"` | no |
| <a name="input_create_policy"></a> [create\_policy](#input\_create\_policy) | Create the policy when the tenant has none, with one POST before the settings are written. It needs<br/>report\_to\_microsoft, which Graph requires to create a policy. Once the POST has worked it is never sent<br/>again, whatever changes later, and a tenant that already has a policy gets no POST at all, so this can stay<br/>on. The plan decides which it is, so do not keep a saved plan for long. With false, a tenant that has no<br/>policy fails the plan. | `bool` | `false` | no |
| <a name="input_ignore_missing_property"></a> [ignore\_missing\_property](#input\_ignore\_missing\_property) | Whether a property this module sends, and Graph returns empty or leaves out, counts as unchanged. A<br/>setting that is false here counts as unchanged either way. Set true if Graph leaves out something it was<br/>sent, which with false shows a change on every plan. | `bool` | `false` | no |
| <a name="input_retry_error_message_regex"></a> [retry\_error\_message\_regex](#input\_retry\_error\_message\_regex) | Regular expressions for answers from Graph to retry on, beyond the errors the provider always retries<br/>(408, 429 and 5xx). Null or an empty list retries only those. The provider tests them against every answer, one<br/>that worked included, with its address and body, so match the words of one error. A 404 cannot be one: it is how<br/>Graph says that the policy is gone. The POST of create\_policy is never retried on these. | `list(string)` | `null` | no |
| <a name="input_send_every_setting"></a> [send\_every\_setting](#input\_send\_every\_setting) | Send all thirteen settings to Graph. With false, six are sent: report\_to\_microsoft, report\_to\_mailbox,<br/>ask\_before\_reporting, always\_report, never\_report and organization\_branding. The other seven are only<br/>compared with what the policy holds, and the plan fails when one differs. That is the default because, on<br/>the tenant this was tested on, Graph refused some of those with a 500, which stops the whole update, and<br/>answered that it had changed the others when it had not. With true, every setting given is sent. | `bool` | `false` | no |
| <a name="input_timeouts"></a> [timeouts](#input\_timeouts) | Timeouts for reading and writing the policy, as Go durations such as 5m. Unset keys use the<br/>provider's defaults, except that create and update use 5m, not 30m: when Graph refuses a setting with a<br/>500, the provider sends the same PATCH again until the timeout. A plan reads the policy with the read<br/>timeout of the last apply too: if that proves too short, set a longer one and run<br/>terraform apply -refresh=false once. | <pre>object({<br/>    create = optional(string, "5m")<br/>    delete = optional(string)<br/>    read   = optional(string)<br/>    update = optional(string, "5m")<br/>  })</pre> | `{}` | no |
| <a name="input_user_reported_settings"></a> [user\_reported\_settings](#input\_user\_reported\_settings) | What happens when a user reports an email. A setting left null is left as the tenant has it, so give<br/>only the ones to manage, and at least one that is sent.<br/><br/>Sent to Graph:<br/><br/>- report\_to\_microsoft: send reported emails to Microsoft for analysis.<br/>- report\_to\_mailbox: send reported emails to the reporting mailbox. With both off, users lose Microsoft's Report<br/>  button.<br/>- ask\_before\_reporting: users can confirm in a popup before they report.<br/>- always\_report: users can report straight away, without a confirmation popup.<br/>- never\_report: users can move the message to another folder without reporting it.<br/>- organization\_branding: put the organisation's logo in the emails to users.<br/><br/>Only compared with the policy, unless send\_every\_setting is true. The plan fails when the policy has another<br/>value:<br/><br/>- report\_from\_quarantine: users can report from the quarantine page.<br/>- notify\_after\_review: email the user who reported a message once an admin has reviewed it.<br/>- custom\_messages: customise the emails that tell users whether a message was phishing, spam or junk.<br/>- custom\_messages\_for\_phishing\_only: use the customised messages only for an email reported as phishing.<br/>- custom\_sender: send the emails to users from the custom sender.<br/>- reporting\_mailbox: the address that receives emails reported as phishing, junk or not junk. "" means none.<br/>- sender\_address: the address of the custom sender. "" means none. | <pre>object({<br/>    always_report                     = optional(bool)<br/>    ask_before_reporting              = optional(bool)<br/>    custom_messages                   = optional(bool)<br/>    custom_messages_for_phishing_only = optional(bool)<br/>    custom_sender                     = optional(bool)<br/>    never_report                      = optional(bool)<br/>    notify_after_review               = optional(bool)<br/>    organization_branding             = optional(bool)<br/>    report_from_quarantine            = optional(bool)<br/>    report_to_mailbox                 = optional(bool)<br/>    report_to_microsoft               = optional(bool)<br/>    reporting_mailbox                 = optional(string)<br/>    sender_address                    = optional(string)<br/>  })</pre> | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_before"></a> [before](#output\_before) | The thirteen settings as the plan of this module's first apply read them, under the input's names, for<br/>putting them back. Null when the tenant had no policy. The state keeps them, so on every later plan they are<br/>still the first ones, not the ones the next apply would replace. Destroy removes them with the rest of the<br/>state. |
| <a name="output_user_reported_settings"></a> [user\_reported\_settings](#output\_user\_reported\_settings) | All thirteen settings as a finished apply leaves them, under the input's names: the ones that are sent as this<br/>configuration gives them, and the rest as the plan read them. After an apply that failed it already shows the<br/>values that were to be sent. A setting changed in the portal that this configuration does not send shows in a<br/>plan as a change to this output only. |
<!-- END_TF_DOCS -->
