terraform {
 required_version = ">= 1.12.0"

 required_providers {
 google = {
 source = "hashicorp/google"
 version = "~> 7.0"
 }
 }
}

# No `provider "google" {}` block — the caller configures the provider (project, region/zone,
# authentication) in the root module. See this suite's authentication-model convention.
#
# MANDATORY CALLER CAVEAT (from the live google_essential_contacts_contact provider docs, carried
# forward verbatim in SCOPE.md): if the caller's provider configuration uses User Application
# Default Credentials (ADC), it MUST also set `billing_project` and `user_project_override = true`
# on the `google` provider block, or the Essential Contacts API returns a 403 at apply. This is a
# caller provider-block concern this module cannot configure — see README.md's GCP Prerequisites
# and Troubleshooting sections.
