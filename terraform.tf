terraform {
  required_version = ">= 1.17.0, < 2.0.0"

  required_providers {
    msgraph = {
      source = "Microsoft/msgraph"
      # 0.6.0 added when to msgraph_resource_action, which the create_policy step sets, and is the
      # floor the other libre-devops msgraph modules use. CI validates and tests on it.
      version = ">= 0.6.0, < 1.0.0"
    }
  }
}
