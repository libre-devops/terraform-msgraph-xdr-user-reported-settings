variable "reporting_mailbox" {
  description = "The mailbox the tenant's policy already holds, to send reports to it as well. Null leaves report_to_mailbox as the tenant has it."
  type        = string
  default     = null
}

variable "sender_address" {
  description = "The custom sender the tenant's policy already uses, for the plan to check. Null leaves both the switch and the address unchecked."
  type        = string
  default     = null
}
