# The YAML uses the module's input names, so it passes straight in. Every setting it leaves out stays
# as the tenant has it.
module "user_reported_settings" {
  source = "../.."

  user_reported_settings = yamldecode(file("${path.module}/settings/user-reported.yaml"))
}
