# -----------------------------------------------------------------------------------------------
# Universal-tail `labels` note (Rule 6 escape clause, precedent: terraform-google-tag-bindings,
# terraform-google-project-iam-bindings).
#
# `google_essential_contacts_contact` exposes NO `labels` argument at all — confirmed against the
# live, resolved `~> 7.0` schema (`terraform providers schema -json`, C:\tmp\gcp_schema\schema.json):
# this resource's only attributes are `deletion_policy`, `email`, `id`, `language_tag`, `name`,
# `notification_category_subscriptions`, `parent`, plus a `timeouts` block. A Contact is a
# notification-routing record, not taggable infrastructure — there is nothing for a `labels`
# variable to plumb into. Per the post-module checklist's own escape hatch, `labels` is omitted
# entirely and documented here rather than stubbed in for form's sake.
# -----------------------------------------------------------------------------------------------

variable "contacts" {
 description = <<-EOT
 Map of caller-chosen stable key => Essential Contacts entry to create, via
 `google_essential_contacts_contact` (additive — creating one contact never affects any other
 contact already registered at the same or a different `parent` scope).

 {
 "billing-team-primary" = {
 parent = "projects/my-prod-project"
 email = "billing-alerts@financialpartners.com"
 language_tag = "en"
 notification_category_subscriptions = ["BILLING", "SUSPENSION"]
 # deletion_policy omitted -> defaults to "DELETE" (the provider's own default; see below)
 }
 "org-security-oncall" = {
 parent = "organizations/456789012345"
 email = "security-oncall@financialpartners.com"
 language_tag = "en"
 notification_category_subscriptions = ["SECURITY", "TECHNICAL"]
 deletion_policy = "PREVENT"
 }
 }

 `parent` (REQUIRED) — the organization/folder/project this contact is registered against, in
 the format `organizations/{organization_id}`, `folders/{folder_id}`, or
 `projects/{project_id}`. This is the resource's own scoping argument, supplied by the caller
 (a literal, or another module's `id`/`name` output, e.g. `terraform-google-folder`) — never a generic
 project/region override this module invents. Scope does NOT inherit up or down: a
 project-level contact does not also receive an org-level notice, and vice versa — a common
 source of caller confusion (see 🧠 Architecture Notes in README.md).

 `email` (REQUIRED) — the address to send notifications to. Per the live provider docs, "This
 does not need to be a Google account" — no domain/format `validation {}` is applied here,
 deliberately, so a non-Google-account address is never rejected at plan time.

 `language_tag` (REQUIRED — confirmed against the live v7.39.0 schema/docs; the provider has NO
 server-side default for this field) — the preferred notification language, an ISO 639-1 code
 (e.g. `"en"`, `"fr"`, `"de"`). Per this suite's optional-with-provider-default convention, `optional(...)` is reserved for
 arguments the provider itself defaults — since the provider does not default this one, this
 module does not invent a silent house default (e.g. defaulting every entry to `"en"`) either.
 Every entry must supply it explicitly.

 `notification_category_subscriptions` (REQUIRED — same no-server-side-default reasoning as
 `language_tag`) — non-empty list of notification categories this contact subscribes to.
 Confirmed legal values (the live `NotificationCategory` enum — cross-checked against three
 independent, authoritative Google sources during this authoring session: the Resource Manager
 REST API reference for `folders.contacts`, the generated client-library `NotificationCategory`
 enum reference, and the `gcloud essential-contacts create --notification-categories` flag help
 — all three agree on the same 9-value set):

 "ALL", "BILLING", "LEGAL", "NOTIFICATION_CATEGORY_UNSPECIFIED", "PRODUCT_UPDATES",
 "SECURITY", "SUSPENSION", "TECHNICAL", "TECHNICAL_INCIDENTS"

 `"NOTIFICATION_CATEGORY_UNSPECIFIED"` is a real, API-accepted enum value but is the enum's
 zero-value ("unrecognized/unspecified") — it is not a meaningful category to explicitly
 subscribe to and is included in the validation allow-list only because it IS a legal value the
 API will not reject, not because it is a recommended one. `"TECHNICAL_INCIDENTS"` is a real
 child category of `"TECHNICAL"` — when assigned, technical-incident notifications route to
 contacts carrying this category instead of `"TECHNICAL"`. `"ALL"` subscribes to every category,
 including any category Google adds in the future.

 `deletion_policy` (optional, default `"DELETE"` — the provider's own bare default, per
 this suite's optional-with-provider-default convention; deliberately NOT overridden to `"PREVENT"` the way `terraform-google-tag-bindings`
 and `terraform-google-kms-keyring` override theirs — this module's own SCOPE.md documents the
 decision to keep the provider default here) — a three-value enum:
 - `"DELETE"` (the provider default) — removing a contact entry is a routine, reversible
 administrative action (personnel/team changes), unlike detaching a TagBinding an IAM
 Condition/Deny policy keys off of, or destroying irrecoverable KMS key material.
 - `"PREVENT"` — blocks any apply/destroy that would remove this contact; an explicit
 per-entry opt-in for a contact the caller judges especially important to guard against
 accidental removal (e.g. a mandatory compliance/security contact).
 - `"ABANDON"` — removes the contact from Terraform state only, without calling the API.

 Changing `parent` or `email` on an existing entry forces replacement of that contact — there is
 no in-place update semantics for those two fields (see 🧠 Architecture Notes in README.md).
 EOT
 type = map(object({
 parent = string
 email = string
 language_tag = string
 notification_category_subscriptions = list(string)
 deletion_policy = optional(string, "DELETE")
 }))
 default = {}

 validation {
 # `parent` format is a closed spec (organization/folder/project resource name) — a genuine
 # case for validation{} per this suite's validation-block convention, catching a plan-time format mistake before
 # Terraform ever calls the API.
 condition = alltrue([
 for k, v in var.contacts: can(regex("^(organizations|folders|projects)/[^/]+$", v.parent))
 ])
 error_message = "contacts: every entry's `parent` must be `organizations/{organization_id}`, `folders/{folder_id}`, or `projects/{project_id}` — a fully-qualified organization/folder/project resource name."
 }

 validation {
 # notification_category_subscriptions is a closed enum on the live NotificationCategory type —
 # validated here rather than left to the API, since the type system alone cannot express "one
 # of these nine strings". See the description heredoc above for the confirmation sources.
 condition = alltrue(flatten([
 for k, v in var.contacts: [
 for category in v.notification_category_subscriptions: contains([
 "ALL", "BILLING", "LEGAL", "NOTIFICATION_CATEGORY_UNSPECIFIED", "PRODUCT_UPDATES",
 "SECURITY", "SUSPENSION", "TECHNICAL", "TECHNICAL_INCIDENTS"
 ], category)
 ]
 ]))
 error_message = "contacts: every value in `notification_category_subscriptions` must be one of \"ALL\", \"BILLING\", \"LEGAL\", \"NOTIFICATION_CATEGORY_UNSPECIFIED\", \"PRODUCT_UPDATES\", \"SECURITY\", \"SUSPENSION\", \"TECHNICAL\", or \"TECHNICAL_INCIDENTS\" (the live NotificationCategory enum)."
 }

 validation {
 # notification_category_subscriptions is a required argument on the underlying resource with
 # no server-side default — an empty list satisfies Terraform's list(string) type but is almost
 # certainly a caller mistake (a contact subscribed to zero categories receives nothing,
 # defeating the purpose of the entry). Caught at plan time rather than left ambiguous at apply.
 condition = alltrue([
 for k, v in var.contacts: length(v.notification_category_subscriptions) > 0
 ])
 error_message = "contacts: `notification_category_subscriptions` must contain at least one category per entry."
 }

 validation {
 # deletion_policy is a closed three-value enum on the live schema — validated here rather than
 # left to the API, since the type system alone cannot express "one of these three strings".
 condition = alltrue([
 for k, v in var.contacts: contains(["DELETE", "PREVENT", "ABANDON"], v.deletion_policy)
 ])
 error_message = "contacts: `deletion_policy`, when set, must be one of \"DELETE\", \"PREVENT\", or \"ABANDON\" (the resource's own closed value set)."
 }
}

variable "timeouts" {
 description = <<-EOT
 Optional create/update/delete timeouts applied uniformly to every
 `google_essential_contacts_contact.contact` instance. Verified against the live schema: this
 resource supports all three of `create`/`update`/`delete` (20 minutes default each, confirmed)
 — unlike `terraform-google-tag-bindings`' `google_tags_tag_binding` (create/delete only), this
 resource has a real in-place update path (`notification_category_subscriptions`,
 `language_tag`, and `deletion_policy` can all be changed without replacement — only `parent`
 and `email` force replacement). A single module-level variable (rather than a per-entry field
 on `var.contacts`) is deliberate: every contact is the same lightweight
 create/update/delete-notification-preferences operation — there is no realistic case for one
 contact needing different timeouts than another in the same module call.
 EOT
 type = object({
 create = optional(string)
 update = optional(string)
 delete = optional(string)
 })
 default = null
}
