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
