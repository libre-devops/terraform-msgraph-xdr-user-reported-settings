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
