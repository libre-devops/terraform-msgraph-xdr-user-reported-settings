<!--
  Header for the complete example README. Edit this file, then run `just docs`
  (or ./Sort-LdoTerraform.ps1 -IncludeExamples) to regenerate the section between the markers.
  The example's main.tf is embedded into the README automatically (see .terraform-docs.yml).
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="200">
    </picture>
  </a>
</div>

# Complete example

One YAML file, [`settings/user-reported.yaml`](./settings/user-reported.yaml): where reports go, what users
can do with a suspicious email, and what they get back.

**This changes settings for the whole tenant, and destroy does not undo them.** Five switches in the file
are written, so any that the tenant has the other way round will change. The sixth, `custom_messages`, is only
checked: the plan fails when the tenant has it on, and says what you can do. The other switches that are only
checked are in the file as comments. See
[What is sent, and what is checked](../../README.md#what-is-sent-and-what-is-checked).

Two input variables add the settings that belong to one tenant. Both default to null:

| Variable | When it is given |
| -------- | ---------------- |
| `reporting_mailbox` | Turns on `report_to_mailbox`. The plan fails unless the policy already holds this mailbox |
| `sender_address` | The plan fails unless the policy already has `custom_sender` on, with this address |

To try it with local state, copy `backend_override.tf.example` to `backend_override.tf`, then run `terraform init`
and `terraform plan`. A plan changes nothing: compare `before` with `user_reported_settings` under
`Changes to Outputs` to see what an apply would change for users.

## Putting the old settings back

`before` holds all thirteen settings as the plan of the first apply read them. Save it before you destroy,
because it goes with the state:

```bash
terraform output -json before > before.json
```

In Windows PowerShell 5.1, use `terraform output -json before | Set-Content -Encoding ascii before.json`.

Then replace `user_reported_settings` in `main.tf`, apply, wait a minute, plan once more, and destroy:

```hcl
  user_reported_settings = jsondecode(file("${path.module}/before.json"))
```

This also undoes what anybody else has changed in the settings that are sent. The
[module's README](../../README.md#putting-settings-back) has a way that puts back only the settings that you name.

A tenant that had no policy has nothing to put back: `before` is null, and the policy stays.

Runs as a service principal with Microsoft Graph `ThreatSubmissionPolicy.ReadWrite.All`.

[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)

<!-- BEGIN_TF_DOCS -->
## Example configuration

`settings/user-reported.yaml`

```yaml
# yaml-language-server: $schema=../../../schema/user-reported-settings.schema.json

# Where a reported email goes. Giving the reporting_mailbox variable sends it to that mailbox as well.
report_to_microsoft: true

# What a user can do with a suspicious email.
ask_before_reporting: true
always_report: true
never_report: false

# The organisation's logo in the emails that users get back. Upload it in the Microsoft 365 admin center first.
organization_branding: true

# These are only checked: the plan fails when the policy has another value.
custom_messages: false
# report_from_quarantine: true
# notify_after_review: true
# custom_messages_for_phishing_only: false
```

`main.tf`

```hcl
# The YAML uses the module's input names, so it passes straight in. The two addresses belong to one
# tenant, so they are input variables, and each one given adds its switch. The plan checks that the
# tenant's policy holds the address, and that its custom sender is on. Without it, both stay as they are.
module "user_reported_settings" {
  source = "../.."

  # Creates the policy in a tenant that has none, and does nothing in one that has.
  create_policy = true

  user_reported_settings = merge(
    yamldecode(file("${path.module}/settings/user-reported.yaml")),
    var.reporting_mailbox == null ? null : { report_to_mailbox = true, reporting_mailbox = var.reporting_mailbox },
    var.sender_address == null ? null : { custom_sender = true, sender_address = var.sender_address },
  )
}
```

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.17.0, < 2.0.0 |
| <a name="requirement_msgraph"></a> [msgraph](#requirement\_msgraph) | >= 0.6.0, < 1.0.0 |

## Providers

No providers.

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_user_reported_settings"></a> [user\_reported\_settings](#module\_user\_reported\_settings) | ../.. | n/a |

## Resources

No resources.

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_reporting_mailbox"></a> [reporting\_mailbox](#input\_reporting\_mailbox) | The mailbox the tenant's policy already holds, to send reports to it as well. Null leaves report\_to\_mailbox as the tenant has it. | `string` | `null` | no |
| <a name="input_sender_address"></a> [sender\_address](#input\_sender\_address) | The custom sender the tenant's policy already uses, for the plan to check. Null leaves both the switch and the address unchecked. | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_before"></a> [before](#output\_before) | The settings as the plan of the first apply read them, or null when the tenant had no policy. |
| <a name="output_user_reported_settings"></a> [user\_reported\_settings](#output\_user\_reported\_settings) | All thirteen settings as a finished apply leaves them: the ones that are sent, and the rest as the plan read them. |
<!-- END_TF_DOCS -->
