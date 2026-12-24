<!--
  Header for the minimal example README. Edit this file, then run `just docs`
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

# Minimal example

One YAML file, [`settings/user-reported.yaml`](./settings/user-reported.yaml), read with `yamldecode`:
emails that users report go to Microsoft for analysis. Every other setting stays as the tenant has it.

This is a setting for the whole tenant, and destroying the example leaves it on. The `before` output
shows what it was. In a tenant that has no policy for user-reported emails yet, the plan fails and says
what to do. Runs as a service principal with Microsoft Graph `ThreatSubmissionPolicy.ReadWrite.All`.

To try it with local state, copy `backend_override.tf.example` to `backend_override.tf`, then run `terraform init`
and `terraform plan`. A plan changes nothing: compare `before` with `user_reported_settings` under
`Changes to Outputs` to see what an apply would change for users.

[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)

<!-- BEGIN_TF_DOCS -->
## Example configuration

`settings/user-reported.yaml`

```yaml
# yaml-language-server: $schema=../../../schema/user-reported-settings.schema.json
report_to_microsoft: true
```

`main.tf`

```hcl
# The YAML uses the module's input names, so it passes straight in. Every setting it leaves out stays
# as the tenant has it.
module "user_reported_settings" {
  source = "../.."

  user_reported_settings = yamldecode(file("${path.module}/settings/user-reported.yaml"))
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

No inputs.

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_before"></a> [before](#output\_before) | The settings as the plan of the first apply read them, or null when the tenant had no policy. |
| <a name="output_user_reported_settings"></a> [user\_reported\_settings](#output\_user\_reported\_settings) | All thirteen settings as a finished apply leaves them: the ones that are sent, and the rest as the plan read them. |
<!-- END_TF_DOCS -->
