# Basic example — matches the README Quick Start.
#
# The caller configures the `google` provider (project, region/zone, authentication) in the root
# module; this module never declares its own provider block. This example's own provider block
# below exists only so the example directory is independently `init`/`validate`-able in isolation
# (per this suite's plan-only posture) — a real composition supplies its own. Remember the ADC/
# `billing_project`/`user_project_override` caveat (README.md's GCP Prerequisites) if the real
# provider block authenticates via User ADCs.

terraform {
 required_version = ">= 1.12.0"

 required_providers {
 google = {
 source = "hashicorp/google"
 version = "~> 7.0"
 }
 }
}

provider "google" {
 project = "casey-prod-networking"
}

module "essential_contacts" {
 source = "git::https://github.com/microsoftexpert/terraform-google-essential-contacts.git?ref=v1.0.0"

 contacts = {
 "billing-team-primary" = {
 parent = "projects/casey-prod-networking"
 email = "billing-alerts@financialpartners.com"
 language_tag = "en"
 notification_category_subscriptions = ["BILLING", "SUSPENSION"]
 }
 }
}

output "contact_ids" {
 value = module.essential_contacts.contact_ids
}
