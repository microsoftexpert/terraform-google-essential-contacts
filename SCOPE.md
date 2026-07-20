# SCOPE.md — terraform-google-essential-contacts

## Design intent
Grants additive Essential Contacts entries via `for_each` over a caller-supplied map of
`{ email, notification_category_subscriptions, language_tag }` entries, using
`google_essential_contacts_contact`, at organization, folder, or project scope. This is an
aggregation module per this suite's aggregation-module convention (no keystone `this`; the resource is named by role — `contact`).
Essential Contacts is Google Cloud's own out-of-band notification channel (billing, security,
technical, legal, product updates) — distinct from `terraform-google-monitoring-alert-policy`'s
`notification_channels` (which route Cloud Monitoring alerting, not GCP-initiated account/service
notices).

## In scope
- `google_essential_contacts_contact.contact` (`for_each` over `var.contacts` — a map keyed by a
  caller-chosen stable key, each entry supplying `email`, `notification_category_subscriptions`,
  and `language_tag`)

## Out of scope / consumed by id
- None — this is a foundational governance module. `parent` is a caller-supplied
  organization/folder/project resource name, not a sibling module's output.

## Consumes
| Input | Type | Source module |
|---|---|---|
| `parent` (`organizations/{organization_id}`, `folders/{folder_id}`, or `projects/{project_id}`) | `string` | Caller's root composition — a literal, or the `name`/`id` output of `terraform-google-folder` when scoping contacts to a specific folder |

## 🔑 Required IAM Roles
- `roles/essentialcontacts.admin` on the target organization/folder/project — grants
  create/update/delete on Essential Contacts entries. **Verification note:** as with the tags
  modules, this role name is Google's documented predefined role for this purpose, but the
  `google_essential_contacts_contact` provider doc itself does not cite an IAM role by name —
  cross-check against the IAM predefined-roles reference before treating this as fully verified in
  a compliance artifact.

## ☁️ GCP Prerequisites
- `essentialcontacts.googleapis.com` API enabled at the target scope.
- **Mandatory provider-configuration caveat, taken verbatim from the live provider docs**: "If you
  are using User ADCs (Application Default Credentials) with this resource, you must specify a
  `billing_project` and set `user_project_override` to true in the provider configuration.
  Otherwise the Essential Contacts API will return a 403 error. Your account must have the
  `serviceusage.services.use` permission on the `billing_project` you defined." This is a caller
  provider-block concern (per this suite's authentication-model convention), not something this module
  can configure — document prominently since it is an unusual, resource-specific requirement that
  otherwise surfaces as a confusing 403 at apply.
- No organization-wide quota concern beyond standard Resource Manager/Essential Contacts API rate
  limits is documented for this resource.

## Emits
| Output | Description | Consumed by |
|---|---|---|
| `contact_ids` | Map (keyed identically to `var.contacts`) of each `google_essential_contacts_contact.contact[*].id` (format `{{name}}`, itself `{resourceType}/{resource_id}/contacts/{contact_id}`) | No module in the initial catalog takes a direct reference; included for composition convenience |

No `self_link` — confirmed via the live schema this resource exports only `id` and `name`.

## Provider gotchas
- **`notification_category_subscriptions` and `language_tag` are BOTH required arguments on this
  resource** (confirmed against the live v7.39.0 schema/docs) — there is no server-side default for
  either. Both fields are modeled as plain required `string`/`list(string)` (no `optional(...)`,
  no house-level default such as `"en"`) within each `contacts` map entry's object type, per
  this suite's optional-with-provider-default convention (`optional(...)` only where the provider itself has a default).
- **The exact enum of legal `notification_category_subscriptions` values — RESOLVED during
  initial authoring.** The live Terraform provider Argument Reference chunk states only
  "(Required) The categories of notifications..." with no value list, so the enum was confirmed
  independently against three authoritative Google sources instead, all in agreement:
  1. The Resource Manager REST API reference (`folders.contacts`, `NotificationCategory` enum).
  2. The generated client-library `NotificationCategory` enum reference (Java docs, mirrors the
     underlying proto).
  3. The `gcloud essential-contacts create --notification-categories` flag help text.

  Confirmed legal values (9 total): `ALL`, `BILLING`, `LEGAL`,
  `NOTIFICATION_CATEGORY_UNSPECIFIED`, `PRODUCT_UPDATES`, `SECURITY`, `SUSPENSION`, `TECHNICAL`,
  `TECHNICAL_INCIDENTS`. `NOTIFICATION_CATEGORY_UNSPECIFIED` is the enum's zero-value — a real,
  API-accepted value but not a meaningful category to explicitly select. `TECHNICAL_INCIDENTS` is
  a genuine override sub-category of `TECHNICAL` (confirmed via all three sources) that does not
  appear in Google's narrative "Manage Essential Contacts" how-to guide — a documentation gap in
  the walkthrough, not evidence the value is illegal. `variables.tf` enforces this 9-value set via
  `validation {}`.
- **`parent` and `email` are force-new; `language_tag`/`notification_category_subscriptions`/
  `deletion_policy` are not** — confirmed against the provider's Go source
  (`resource_essential_contacts_contact.go`, `ForceNew: true` present only on `parent` and
  `email`). This distinction is invisible in the `terraform providers schema -json` wire format,
  which does not serialize force-new/immutability flags — the schema-JSON fallback alone would not
  have surfaced this; the provider source was the ground truth here.
- `parent` scope (organization/folder/project) determines who receives notifications — there is no
  automatic upward or downward inheritance visible from this resource alone; a project-level
  contact does not automatically also receive an org-level notice, and vice versa. A common source
  of caller confusion — documented explicitly in README.md.
- **`deletion_policy` defaults to `DELETE` — the provider's own bare default, kept as-is (a
  deliberate decision, not an oversight).** `PREVENT`/`ABANDON` are available as an explicit,
  per-contact opt-in guard (same three-value-enum *mechanism* as the tags modules and
  `google_kms_crypto_key`, but NOT the same overridden *default* — this module does not follow
  `terraform-google-tag-bindings`/`terraform-google-kms-keyring` in flipping the default to `PREVENT`). Removing
  an Essential Contacts entry is judged a routine, reversible administrative action (personnel/team
  changes) rather than something with the governance/data-loss severity of an unbound TagBinding or
  a destroyed KMS key — see README.md's Design Principles for the full rationale.
- Timeouts: `create`/`update`/`delete` are all supported (20 minutes default each, confirmed) —
  unlike `terraform-google-tag-bindings`, this resource's universal-tail `timeouts` variable can mirror
  all three.
- No `labels` argument exists on this resource — Rule 6 escape clause applies.

## Design decisions
- `var.contacts` is a `map(object({ parent = string, email = string, language_tag = string,
  notification_category_subscriptions = list(string), deletion_policy = optional(string,
  "DELETE") }))` keyed by a caller-chosen stable string, so removing one contact never re-keys or
  forces replacement of any other entry.
- No `validation {}` on `email` (open-ended — "does not need to be a Google account" per the
  provider docs, so no domain restriction is assumed).
- `notification_category_subscriptions` is validated against the confirmed 9-value enum (see
  Provider gotchas above) plus a minimum-length check (`length(...) > 0`) — an empty list satisfies
  Terraform's `list(string)` type but is almost certainly a caller mistake (a contact subscribed to
  zero categories receives nothing), so it is caught at plan time rather than left ambiguous.
- `deletion_policy` defaults to `"DELETE"` (the provider's own default) rather than being overridden
  to `"PREVENT"` — a deliberate departure from the `terraform-google-tag-bindings`/`terraform-google-kms-keyring`
  precedent, on the judgment that a contact entry is lower-stakes to lose than a TagBinding or a
  KMS key (see Provider gotchas above and README.md's Design Principles).
