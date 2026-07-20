# ☁️ Google Cloud **Essential Contacts** Terraform Module

> Registers Essential Contacts entries via `google_essential_contacts_contact`, at organization, folder, or project scope, targeting `hashicorp/google ~> 7.0`.

![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12.0-7B42BC?logo=terraform&logoColor=white)
![Google Provider](https://img.shields.io/badge/google-~%3E7.0-4285F4?logo=googlecloud&logoColor=white)
![Module Version](https://img.shields.io/badge/module-v1.0.0-1F6FEB)
![Module Type](https://img.shields.io/badge/type-aggregation-8957E5)
![Resources](https://img.shields.io/badge/resources-1_(for__each)-2E7D32)
![Posture](https://img.shields.io/badge/posture-plan--only-174EA6)

---

## 🧩 Overview

- 📬 Registers one Essential Contacts entry per map entry, via `google_essential_contacts_contact.contact` — additive, one contact per `(parent, email)` pair.
- 🗺️ No keystone `this` — this is an aggregation module. The single resource is named by role: `contact`.
- 🚫 Never creates the organization/folder/project it registers a contact against — `parent` is always a caller-supplied resource name (a literal, or a sibling module's `id`/`name` output).
- 📨 Essential Contacts is Google Cloud's own out-of-band notification channel (billing, security, technical, legal, product updates) — distinct from `terraform-google-monitoring-alert-policy`'s `notification_channels`, which route Cloud Monitoring alerting, not GCP-initiated account/service notices.
- 🔓 `deletion_policy` defaults to the provider's own `"DELETE"` — deliberately **not** overridden to `"PREVENT"` the way `terraform-google-tag-bindings`/`terraform-google-kms-keyring` override theirs (see 🧱 Design Principles).
- 📤 Emits a `contact_ids` map for composition convenience; no `self_link` exists on this resource family.

> 💡 **Why it matters:** Essential Contacts is how Google Cloud reaches a human outside the console/IAM surface entirely — billing suspension warnings, security incidents, and legal/compliance notices route here regardless of who currently holds IAM access to a project. A project or folder with no Essential Contacts entries relies on whoever happens to hold `roles/owner` noticing the GCP Console banner; this module exists to make that notification path an explicit, reviewable Terraform artifact instead of tribal knowledge.

---

## ❤️ Support this project

If these Terraform modules have been helpful to you or your organization, I'd appreciate your support in any of the following ways:

- ⭐ **Star this repository** to help others discover this Terraform module.
- 🤝 **Connect with me on LinkedIn:** [linkedin.com/in/microsoftexpert](https://www.linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

Whether it's a star, a professional connection, or a coffee, every gesture helps keep these modules actively maintained and continually improving. Thank you for being part of the community!

---

## 🗺️ Where this fits

```mermaid
flowchart LR
 FOLDER["terraform-google-folder"]
 LITERAL["Literal organization / project parent<br/>(caller-supplied, no sibling module)"]
 THIS["terraform-google-essential-contacts"]
 LEAF["contact_ids<br/>(terminal - no sibling consumer yet)"]

 FOLDER -.->|"name output ('folders/{folder_id}') consumed as parent input"| THIS
 LITERAL -->|"'organizations/{id}' or 'projects/{id}' consumed as parent input"| THIS
 THIS -->|"contact_ids"| LEAF

 style THIS fill:#4285F4,color:#ffffff
 style FOLDER fill:#174EA6,color:#ffffff
 style LITERAL fill:#E8EAED,color:#202124
 style LEAF fill:#E8EAED,color:#202124
```

`terraform-google-folder` is the one sibling module in the initial catalog whose output directly feeds this module's `parent` input — its `name` output (already in `folders/{folder_id}` form) satisfies the `parent` argument with no caller-side reformatting needed, when contacts are scoped to a specific folder. The other common case needs no sibling module at all: a literal `organizations/{organization_id}` or `projects/{project_id}` string the caller's composition already knows (e.g. from a `data "google_project"` lookup or a hardcoded org id) — dashed vs. solid edges above distinguish the "optional sibling module" case from the "always available, no dependency" literal case. This module's `contact_ids` output is a terminal/leaf node — no module in the initial catalog consumes it directly (included for composition convenience, e.g. an external readiness check).

---

## 🧬 What this builds

```mermaid
flowchart LR
 VC["var.contacts (map, for_each)"]
 VT["var.timeouts"]
 RES["google_essential_contacts_contact.contact[each.key]"]
 PARENT["Existing organization / folder / project<br/>(parent, caller-supplied)"]
 OID["output: contact_ids"]

 VC -->|"parent, email, language_tag, notification_category_subscriptions, deletion_policy"| RES
 VT -->|"create, update, delete"| RES
 RES -.->|"registers against"| PARENT
 RES -->|"id"| OID

 style RES fill:#4285F4,color:#ffffff
 style VC fill:#E8EAED,color:#202124
 style VT fill:#E8EAED,color:#202124
 style PARENT fill:#E8EAED,color:#202124
 style OID fill:#E8EAED,color:#202124
```

**Resource inventory:**

| Resource | Cardinality | Notes |
|---|---|---|
| `google_essential_contacts_contact.contact` | `for_each` over `var.contacts` (0..N) | One resource instance per map entry; registers a notification contact against an existing organization/folder/project |

---

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/google` | `~> 7.0` |
| Provider block | None — the caller configures `google` (project, region/zone, auth) in the root module |

**Schema notes that bite:**

- `parent` and `email` are **force-new** (confirmed against the provider's Go source — `ForceNew: true` on both fields; this is not visible in the `terraform providers schema -json` wire format, which does not serialize force-new/immutability). Changing either on an existing entry destroys and recreates that contact. `language_tag`, `notification_category_subscriptions`, and `deletion_policy` all support in-place update — no replacement.
- `language_tag` and `notification_category_subscriptions` are **both required arguments with no server-side default** (confirmed against the live `~> 7.0` (7.39.0) schema) — unlike most modules' optional fields, there is no provider default this module could fall back to.
- `notification_category_subscriptions`' legal values (the `NotificationCategory` enum) are **not enumerated in the Terraform provider's own Argument Reference text** — the live doc chunk states only "(Required) The categories of notifications..." with no value list. This module's `validation {}` block enumerates the confirmed 9-value set instead, cross-checked during authoring against three independent, authoritative Google sources: the Resource Manager REST API reference (`folders.contacts`), the generated client-library `NotificationCategory` enum reference, and the `gcloud essential-contacts create --notification-categories` flag help — all three agree.
- `deletion_policy` defaults to `"DELETE"` at the provider level; this module does **not** override that default (see 🧱 Design Principles) — `"PREVENT"`/`"ABANDON"` remain available as an explicit per-entry opt-in.
- No `labels` argument and no `self_link` attribute exist on this resource's schema (confirmed against the live schema — the only attributes beyond the arguments above are `id` and `name`).
- `create`/`update`/`delete` timeouts are all supported (20 minutes default each, confirmed) — unlike `terraform-google-tag-bindings`' `google_tags_tag_binding` (create/delete only), this resource has a genuine in-place update path.

---

## 🔑 Required IAM Roles

- `roles/essentialcontacts.admin` on the target organization/folder/project — grants create/update/delete on Essential Contacts entries.

**Verification note** (carried forward verbatim from SCOPE.md, not independently re-confirmed during this session): this role name is Google's documented predefined role for this exact purpose, but the `google_essential_contacts_contact` provider doc itself does not cite an IAM role by name — cross-check against the IAM predefined-roles reference (or `gcloud iam roles describe roles/essentialcontacts.admin`) before treating this as fully verified in a compliance artifact.

---

## ☁️ GCP Prerequisites

- `essentialcontacts.googleapis.com` API enabled at the target scope (via `terraform-google-project-services` or the equivalent folder/org-level enablement).
- **Mandatory provider-configuration caveat, taken verbatim from the live provider docs (carried forward from SCOPE.md — easy to bury, and it otherwise surfaces as a confusing 403 at apply):** "If you are using User ADCs (Application Default Credentials) with this resource, you must specify a `billing_project` and set `user_project_override` to true in the provider configuration. Otherwise the Essential Contacts API will return a 403 error. Your account must have the `serviceusage.services.use` permission on the `billing_project` you defined." This is a caller provider-block concern (per this suite's authentication-model convention) — this module cannot configure it.
- No organization-wide quota concern beyond standard Resource Manager/Essential Contacts API rate limits is documented for this resource.

---

## 📁 Module Structure

```
terraform-google-essential-contacts/
├── providers.tf # required_providers (hashicorp/google ~> 7.0) + required_version — no provider {} block
├── variables.tf # var.contacts (map(object({parent, email, language_tag, notification_category_subscriptions, deletion_policy}))) + var.timeouts
├── main.tf # google_essential_contacts_contact.contact, for_each over var.contacts, dynamic timeouts block
├── outputs.tf # contact_ids — no self_link (resource exports neither self_link nor etag)
├── README.md # this file
├── SCOPE.md # cross-module contract
└── examples/ # runnable example matching the Quick Start below
```

---

## ⚙️ Quick Start

The caller configures the `google` provider (project, region/zone, authentication) in the root module — this module never declares its own provider block. Remember the ADC/`billing_project`/`user_project_override` caveat above if the caller's provider block uses User ADCs.

```hcl
module "essential_contacts" {
  source = "git::https://github.com/microsoftexpert/terraform-google-essential-contacts.git?ref=v1.0.0"

  contacts = {
    "billing-team-primary" = {
      parent                              = "projects/casey-prod-networking"
      email                               = "billing-alerts@financialpartners.com"
      language_tag                        = "en"
      notification_category_subscriptions = ["BILLING", "SUSPENSION"]
    }
  }
}
```

---

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Source module |
|---|---|---|
| `parent` (`organizations/{organization_id}`, `folders/{folder_id}`, or `projects/{project_id}`) | `string` | Caller's root composition — a literal, or `terraform-google-folder`'s `name` output when scoping contacts to a specific folder |

**Emits**

| Output | Description | Consumed by |
|---|---|---|
| `contact_ids` | Map (keyed identically to `var.contacts`) of each `google_essential_contacts_contact.contact` entry's `id` (`"{resourceType}/{resource_id}/contacts/{contact_id}"` format) | No module in the initial catalog takes a direct reference; included for composition convenience |

---

## 📚 Example Library

<details><summary><strong>1 · Minimal contact on a project</strong></summary>

```hcl
module "essential_contacts" {
  source = "git::https://github.com/microsoftexpert/terraform-google-essential-contacts.git?ref=v1.0.0"

  contacts = {
    "billing-team-primary" = {
      parent                              = "projects/casey-prod-networking"
      email                               = "billing-alerts@financialpartners.com"
      language_tag                        = "en"
      notification_category_subscriptions = ["BILLING"]
    }
  }
}
```

> 💡 The empty call (`contacts = {}`) registers nothing — the secure default for this module is zero contacts. `deletion_policy` is omitted here, so it defaults to the provider's own `"DELETE"`.

</details>

<details><summary><strong>2 · Contact on a folder</strong></summary>

```hcl
module "essential_contacts" {
  source = "git::https://github.com/microsoftexpert/terraform-google-essential-contacts.git?ref=v1.0.0"

  contacts = {
    "eng-folder-technical" = {
      parent                              = "folders/987654321098"
      email                               = "eng-oncall@financialpartners.com"
      language_tag                        = "en"
      notification_category_subscriptions = ["TECHNICAL"]
    }
  }
}
```

> ℹ️ A folder-level contact receives notices for the folder resource itself only — it does not automatically also receive notices for projects created inside that folder (see 🧠 Architecture Notes).

</details>

<details><summary><strong>3 · Contact on an organization</strong></summary>

```hcl
module "essential_contacts" {
  source = "git::https://github.com/microsoftexpert/terraform-google-essential-contacts.git?ref=v1.0.0"

  contacts = {
    "org-legal-compliance" = {
      parent                              = "organizations/456789012345"
      email                               = "legal-compliance@financialpartners.com"
      language_tag                        = "en"
      notification_category_subscriptions = ["LEGAL"]
    }
  }
}
```

> ⚠️ An organization-level contact receives notices scoped to the organization resource only — it does not automatically also receive project- or folder-level notices. Register a contact at every scope that genuinely needs one.

</details>

<details><summary><strong>4 · Subscribing to ALL categories</strong></summary>

```hcl
module "essential_contacts" {
  source = "git::https://github.com/microsoftexpert/terraform-google-essential-contacts.git?ref=v1.0.0"

  contacts = {
    "org-security-oncall" = {
      parent                              = "organizations/456789012345"
      email                               = "security-oncall@financialpartners.com"
      language_tag                        = "en"
      notification_category_subscriptions = ["ALL"]
    }
  }
}
```

> 💡 `"ALL"` subscribes to every notification category, including any category Google adds in the future — appropriate for a catch-all distribution list rather than a category-specific contact.

</details>

<details><summary><strong>5 · Multiple categories on one contact</strong></summary>

```hcl
module "essential_contacts" {
  source = "git::https://github.com/microsoftexpert/terraform-google-essential-contacts.git?ref=v1.0.0"

  contacts = {
    "platform-team-multi" = {
      parent                              = "projects/casey-prod-networking"
      email                               = "platform-team@financialpartners.com"
      language_tag                        = "en"
      notification_category_subscriptions = ["SECURITY", "TECHNICAL", "SUSPENSION"]
    }
  }
}
```

> 💡 `notification_category_subscriptions` is a list per entry — one contact can subscribe to several categories in a single `google_essential_contacts_contact`, unlike `terraform-google-tag-bindings`, which needs one map entry per binding.

</details>

<details><summary><strong>6 · TECHNICAL_INCIDENTS override category</strong></summary>

```hcl
module "essential_contacts" {
  source = "git::https://github.com/microsoftexpert/terraform-google-essential-contacts.git?ref=v1.0.0"

  contacts = {
    "incident-response-team" = {
      parent                              = "projects/casey-prod-networking"
      email                               = "incident-response@financialpartners.com"
      language_tag                        = "en"
      notification_category_subscriptions = ["TECHNICAL_INCIDENTS"]
    }
  }
}
```

> ℹ️ `"TECHNICAL_INCIDENTS"` is a child category of `"TECHNICAL"` — when assigned, technical-incident notifications route to contacts carrying this category instead of `"TECHNICAL"`. Confirmed against the live `NotificationCategory` enum (see ✅ Provider / Versions); not called out in the narrative Essential Contacts how-to guide, only in the enum/CLI references.

</details>

<details><summary><strong>7 · Explicit deletion_policy = "PREVENT"</strong></summary>

```hcl
module "essential_contacts" {
  source = "git::https://github.com/microsoftexpert/terraform-google-essential-contacts.git?ref=v1.0.0"

  contacts = {
    "org-mandatory-compliance-contact" = {
      parent                              = "organizations/456789012345"
      email                               = "compliance@financialpartners.com"
      language_tag                        = "en"
      notification_category_subscriptions = ["LEGAL"]
      deletion_policy                     = "PREVENT"
    }
  }
}
```

> 🔒 Opting into `"PREVENT"` blocks any apply/destroy that would remove this contact — appropriate for a mandatory compliance contact the caller wants to guard against accidental removal, distinct from this module's default (`"DELETE"`, the provider's own bare default).

</details>

<details><summary><strong>8 · deletion_policy = "ABANDON"</strong></summary>

```hcl
module "essential_contacts" {
  source = "git::https://github.com/microsoftexpert/terraform-google-essential-contacts.git?ref=v1.0.0"

  contacts = {
    "legacy-project-being-decommissioned" = {
      parent                              = "projects/casey-legacy-sandbox"
      email                               = "sandbox-owner@financialpartners.com"
      language_tag                        = "en"
      notification_category_subscriptions = ["TECHNICAL"]
      deletion_policy                     = "ABANDON"
    }
  }
}
```

> ℹ️ `"ABANDON"` removes the contact from Terraform state only, without calling the API — useful when the project is being decommissioned entirely outside Terraform.

</details>

<details><summary><strong>9 · Non-English language_tag</strong></summary>

```hcl
module "essential_contacts" {
  source = "git::https://github.com/microsoftexpert/terraform-google-essential-contacts.git?ref=v1.0.0"

  contacts = {
    "eu-region-team" = {
      parent                              = "projects/casey-prod-eu-networking"
      email                               = "eu-team@financialpartners.com"
      language_tag                        = "fr"
      notification_category_subscriptions = ["TECHNICAL", "SECURITY"]
    }
  }
}
```

> 💡 `language_tag` is REQUIRED per entry with no house-level default — every entry must state its preferred ISO 639-1 language explicitly, even a common one like `"en"`.

</details>

<details><summary><strong>10 · Custom create/update/delete timeouts</strong></summary>

```hcl
module "essential_contacts" {
  source = "git::https://github.com/microsoftexpert/terraform-google-essential-contacts.git?ref=v1.0.0"

  contacts = {
    "billing-team-primary" = {
      parent                              = "projects/casey-prod-networking"
      email                               = "billing-alerts@financialpartners.com"
      language_tag                        = "en"
      notification_category_subscriptions = ["BILLING"]
    }
  }

  timeouts = {
    create = "30m"
    update = "30m"
    delete = "30m"
  }
}
```

> ℹ️ `var.timeouts` is a single, module-level value applied identically to every `for_each` contact instance — there is no per-entry timeouts field (every contact is the same lightweight create/update/delete operation).

</details>

<details><summary><strong>11 · Multiple contacts in one apply</strong></summary>

```hcl
module "essential_contacts" {
  source = "git::https://github.com/microsoftexpert/terraform-google-essential-contacts.git?ref=v1.0.0"

  contacts = {
    "billing-team-primary" = { parent = "projects/casey-prod-networking", email = "billing-alerts@financialpartners.com", language_tag = "en", notification_category_subscriptions = ["BILLING"] }
    "security-oncall"      = { parent = "projects/casey-prod-networking", email = "security-oncall@financialpartners.com", language_tag = "en", notification_category_subscriptions = ["SECURITY"] }
    "legal-compliance"     = { parent = "projects/casey-prod-networking", email = "legal-compliance@financialpartners.com", language_tag = "en", notification_category_subscriptions = ["LEGAL"] }
  }
}
```

> 💡 Each map entry is an independent `google_essential_contacts_contact` — one project can have as many distinct contact entries (different emails, different category subscriptions) as needed.

</details>

<details><summary><strong>12 · Removing a contact safely</strong></summary>

```hcl
module "essential_contacts" {
  source = "git::https://github.com/microsoftexpert/terraform-google-essential-contacts.git?ref=v1.0.0"

  contacts = {
    "billing-team-primary" = { parent = "projects/casey-prod-networking", email = "billing-alerts@financialpartners.com", language_tag = "en", notification_category_subscriptions = ["BILLING"] }
    # "security-oncall" removed — only this entry's contact is deregistered on the next apply
    "legal-compliance" = { parent = "projects/casey-prod-networking", email = "legal-compliance@financialpartners.com", language_tag = "en", notification_category_subscriptions = ["LEGAL"] }
  }
}
```

> 💡 Because keys are stable strings (not derived from `parent`/`email`), deleting an entry from the middle of the map only destroys that one `google_essential_contacts_contact` resource — every other entry's resource address is untouched. If that removed entry had `deletion_policy = "PREVENT"`, the apply fails until the caller explicitly sets `"DELETE"` for it first.

</details>

<details><summary><strong>13 · Invalid notification_category_subscriptions value (what not to do)</strong></summary>

```hcl
# This will FAIL terraform plan — "URGENT" is not a legal NotificationCategory value.
module "essential_contacts" {
  source = "git::https://github.com/microsoftexpert/terraform-google-essential-contacts.git?ref=v1.0.0"

  contacts = {
    "bad-category-value" = {
      parent                              = "projects/casey-prod-networking"
      email                               = "someone@financialpartners.com"
      language_tag                        = "en"
      notification_category_subscriptions = ["URGENT"] # WRONG — not a legal NotificationCategory value
    }
  }
}
```

> ⚠️ This module's `validation {}` block rejects this at `terraform plan` time with an explicit error naming the `contacts` variable — catching the mistake before Terraform ever calls the API. Legal values: `"ALL"`, `"BILLING"`, `"LEGAL"`, `"NOTIFICATION_CATEGORY_UNSPECIFIED"`, `"PRODUCT_UPDATES"`, `"SECURITY"`, `"SUSPENSION"`, `"TECHNICAL"`, `"TECHNICAL_INCIDENTS"`.

</details>

<details><summary><strong>14 · Contact built from terraform-google-folder's output</strong></summary>

```hcl
module "engineering_folder" {
  source = "git::https://github.com/microsoftexpert/terraform-google-folder.git?ref=v1.0.0"

  display_name = "engineering"
  parent       = "organizations/456789012345"
}

module "essential_contacts" {
  source = "git::https://github.com/microsoftexpert/terraform-google-essential-contacts.git?ref=v1.0.0"

  contacts = {
    "eng-folder-technical" = {
      # terraform-google-folder's `name` output is already in "folders/{folder_id}" form — no
      # caller-side reformatting needed to satisfy this module's `parent` input.
      parent                              = module.engineering_folder.name
      email                               = "eng-oncall@financialpartners.com"
      language_tag                        = "en"
      notification_category_subscriptions = ["TECHNICAL"]
    }
  }
}
```

> 💡 Unlike `terraform-google-tag-bindings` (which needs the caller to prepend `//cloudresourcemanager.googleapis.com/` to a folder id), this module's `parent` accepts `terraform-google-folder`'s `name` output directly, with no string transformation.

</details>

<details><summary><strong>15 · 🏗️ End-to-end composition</strong></summary>

```hcl
module "engineering_folder" {
  source = "git::https://github.com/microsoftexpert/terraform-google-folder.git?ref=v1.0.0"

  display_name = "engineering"
  parent       = "organizations/456789012345"
}

data "google_project" "prod_networking" {
  project_id = "casey-prod-networking"
}

module "essential_contacts" {
  source = "git::https://github.com/microsoftexpert/terraform-google-essential-contacts.git?ref=v1.0.0"

  contacts = {
    # Sibling module output -> this module's parent input, matching SCOPE.md's Consumes contract.
    "eng-folder-technical" = {
      parent                              = module.engineering_folder.name
      email                               = "eng-oncall@financialpartners.com"
      language_tag                        = "en"
      notification_category_subscriptions = ["TECHNICAL", "SECURITY"]
    }

    # Literal project parent — no sibling module dependency required for this entry.
    "prod-networking-billing" = {
      parent                              = "projects/${data.google_project.prod_networking.project_id}"
      email                               = "billing-alerts@financialpartners.com"
      language_tag                        = "en"
      notification_category_subscriptions = ["BILLING", "SUSPENSION"]
      deletion_policy                     = "PREVENT"
    }
  }
}
```

> 💡 This mirrors SCOPE.md's documented Consumes relationship exactly: `terraform-google-folder`'s `name` output feeds this module's `parent` field directly for the folder-scoped entry, while the second entry demonstrates the literal-parent case (a `data "google_project"` lookup formatted into the `projects/{project_id}` form) that needs no sibling module at all.
>
> ⚠️ The billing contact opts into `deletion_policy = "PREVENT"` — an intentional per-entry guard for a contact the caller judges important enough to protect from accidental removal, overriding this module's own default of `"DELETE"`.

</details>

---

## 📥 Inputs

| Name | Type | Default | Required | Notes |
|---|---|---|---|---|
| `contacts` | `map(object({...}))` | `{}` | No | Map of caller-chosen key → `{ parent, email, language_tag, notification_category_subscriptions, deletion_policy }`. Empty map registers nothing (secure default). `parent`, `email`, `language_tag`, and `notification_category_subscriptions` are REQUIRED per entry — no server-side default exists for any of them. `deletion_policy` defaults to `"DELETE"` per entry. |
| `timeouts` | `object({ create, update, delete })` | `null` | No | Module-level, applied identically to every contact instance. All three of create/update/delete exist on this resource. |

<details>
<summary>Full <code>object</code> schemas</summary>

```hcl
variable "contacts" {
  type = map(object({
    parent                              = string
    email                               = string
    language_tag                        = string
    notification_category_subscriptions = list(string)
    deletion_policy                     = optional(string, "DELETE")
  }))
  default = {}
}

variable "timeouts" {
  type = object({
    create = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = null
}
```

No `labels` variable exists on this module — `google_essential_contacts_contact`'s schema exposes no `labels` argument. See 🧠 Architecture Notes.

</details>

---

## 🧾 Outputs

| Output | Description | Sensitive? |
|---|---|---|
| `contact_ids` | Map (keyed identically to `var.contacts`) of each contact's `id` (`"{resourceType}/{resource_id}/contacts/{contact_id}"` format) | No |

This resource family exports no `self_link` — `id` above is its only identity form.

---

## 🧠 Architecture Notes

- **`parent` and `email` are force-new; `language_tag`/`notification_category_subscriptions`/`deletion_policy` are not.** Confirmed against the provider's Go source (`ForceNew: true` on `parent` and `email` only) — this distinction is invisible in the `terraform providers schema -json` wire format, which does not serialize force-new/immutability flags. Changing a contact's category subscriptions or preferred language is a normal in-place update; changing who it's registered against or its email address always destroys and recreates the record.
- **`language_tag` and `notification_category_subscriptions` are both required, with no server-side default.** Confirmed against the live v7.39.0 schema/docs. Per this suite's optional-with-provider-default convention, this module does not invent a silent house default (e.g. defaulting every entry's `language_tag` to `"en"`) for a field the provider itself does not default — every entry must supply both explicitly.
- **`notification_category_subscriptions`' enum was NOT enumerated in the Terraform provider's own docs, and required independent verification.** The live Argument Reference chunk states only "(Required) The categories of notifications..." with no value list. This module's `validation {}` enumerates the 9-value set (`ALL`, `BILLING`, `LEGAL`, `NOTIFICATION_CATEGORY_UNSPECIFIED`, `PRODUCT_UPDATES`, `SECURITY`, `SUSPENSION`, `TECHNICAL`, `TECHNICAL_INCIDENTS`) confirmed during this authoring session against three independent, authoritative Google sources: the Resource Manager REST API reference (`folders.contacts`), the generated client-library `NotificationCategory` enum reference, and the `gcloud essential-contacts create --notification-categories` flag help — all three agree on the same set. `NOTIFICATION_CATEGORY_UNSPECIFIED` is included because it is a real, API-accepted value (the enum's zero-value), not because it is a meaningful category to select. `TECHNICAL_INCIDENTS` is a real override sub-category of `TECHNICAL`, confirmed via the same three sources, though it does not appear in Google's narrative "Manage Essential Contacts" how-to guide.
- **`parent` scope does not inherit up or down.** A project-level contact does not also receive an org-level notice, and vice versa — there is no automatic inheritance visible from this resource alone. Register a contact explicitly at every scope that genuinely needs one; a common source of caller confusion.
- **`deletion_policy` defaults to `"DELETE"` — the provider's own bare default, kept as-is.** Unlike `terraform-google-tag-bindings` (which overrides its resource's default to `"PREVENT"` because a TagBinding is frequently the mechanism an IAM Condition or Deny policy keys off of) or `terraform-google-kms-keyring` (which overrides to `"PREVENT"` because destroying key material is irrecoverable), removing an Essential Contacts entry is a routine, reversible administrative action — personnel changes, team reorganizations. This module's own SCOPE.md documents this as a deliberate decision, not an oversight. `"PREVENT"` remains available as an explicit per-entry opt-in for a contact the caller judges especially important to guard (e.g. a mandatory compliance contact — see Example 7).
- **No `labels`, no `self_link`.** Confirmed against the live schema — this resource's only attributes beyond its arguments are `id` and `name`. A Contact is a notification-routing record, not taggable infrastructure; declaring a `labels` variable would be a dead input with no effect on `main.tf`.
- **`for_each` key stability.** `var.contacts` is keyed by a caller-chosen stable string, never derived from `parent`/`email`. Removing a middle entry destroys only that resource instance — no other contact is re-keyed or forced to replace.
- **Mandatory ADC/`billing_project`/`user_project_override` caveat.** If the caller's `google` provider block authenticates via User ADCs, it must also set `billing_project` and `user_project_override = true`, or every API call this resource makes returns a 403. This module cannot configure the caller's provider block — see ☁️ GCP Prerequisites and 🔍 Troubleshooting.
- **This module never creates the organization/folder/project it registers against.** `parent` is always caller-supplied (a literal string, or a sibling module's output such as `terraform-google-folder`'s `name`) — this module only registers a contact against an already-existing scope.

---

## 🧱 Design Principles

| Concern | Secure default | Opt-out (explicit) |
|---|---|---|
| Contact deletion protection | `deletion_policy` defaults to `"DELETE"` — the provider's own default, kept as-is (a routine/reversible operation, unlike a TagBinding or KMS key) | Caller sets `deletion_policy = "PREVENT"` (or `"ABANDON"`) per entry for a contact worth explicitly guarding |
| Default registrations | `var.contacts` defaults to `{}` — the empty call registers nothing | Caller supplies explicit map entries |
| Required scoping fields | `language_tag` and `notification_category_subscriptions` are REQUIRED per entry — no silent house default is invented for a field the provider itself does not default | N/A — caller must supply both explicitly, matching the provider's own required-argument contract |
| Category enum enforcement | `notification_category_subscriptions` values are validated at plan time against the confirmed 9-value `NotificationCategory` enum | N/A — an unconfirmed/guessed value list is never accepted silently; the API remains the final authority if this enum is ever extended |
| Cross-module boundary | This module never creates the organization/folder/project it registers a contact against | N/A — keeps "define the scope" and "register a contact within it" as separate concerns |
| Authoritative registration | Only the additive `google_essential_contacts_contact` is created; there is no authoritative "set all contacts on this resource" resource in the provider to avoid in the first place | N/A |

---

## 🚀 Runbook

```powershell
cd C:\GitHubCode\newgooglecloudmodules\terraform-google-essential-contacts
terraform init -backend=false
terraform validate
terraform fmt -check
```

Pin `?ref=v1.0.0` in every consuming composition — never a branch. This library is plan-only; a human applies from CI with valid credentials (ADC or Workload Identity Federation), remembering the `billing_project`/`user_project_override` caveat if using ADC.

---

## 🧪 Testing

`terraform init -backend=false && terraform validate && terraform fmt -check` is the entire offline proof gate for this module: `validate` confirms internal type/reference consistency (e.g. that `var.contacts`' object shape is well-formed and every reference resolves), and `fmt -check` confirms canonical formatting. Neither can catch GCP API-level rejections — a `parent` scope the applying principal lacks `roles/essentialcontacts.admin` on, a missing `billing_project`/`user_project_override` provider setting (a 403 invisible to `plan`), or a `deletion_policy = "PREVENT"` guard blocking a real destroy are all invisible to this proof gate and surface only at `apply` time in a real project, per this suite's Plan-only posture convention.

The `notification_category_subscriptions` enum was confirmed during this authoring session against three independent, authoritative Google sources (see 🧠 Architecture Notes) rather than left as an unvalidated `list(string)` — this module's `validation {}` block is a genuine plan-time proof for that field, not merely documentation. It cannot, however, prove the enum stays complete if Google adds a tenth category in the future; a subsequent authoring session should re-verify against the live sources before assuming this list is still exhaustive.

The `examples/` directory exists so a consuming GitHub Actions workflow can run a real `terraform plan` against a real project as part of that pipeline's own review gate.

---

## 💬 Example Output

```
$ terraform output

contact_ids = {
 "billing-team-primary" = "projects/casey-prod-networking/contacts/1234567890123456789"
}
```

> ℹ️ The exact `{resourceType}/{resource_id}/contacts/{contact_id}` shape above is illustrative — this library is plan-only and has not verified the literal value against a real apply. Treat this as representative of the documented shape, not a guaranteed literal value.

---

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `terraform apply` fails with a 403 from the Essential Contacts API | Caller's provider block uses User ADCs without `billing_project`/`user_project_override = true` | Set both on the `google` provider block; confirm the account has `serviceusage.services.use` on that billing project |
| `terraform plan` fails with "contacts: every value in `notification_category_subscriptions` must be one of..." | A category string was mistyped or is not a real `NotificationCategory` value | Use one of `"ALL"`, `"BILLING"`, `"LEGAL"`, `"NOTIFICATION_CATEGORY_UNSPECIFIED"`, `"PRODUCT_UPDATES"`, `"SECURITY"`, `"SUSPENSION"`, `"TECHNICAL"`, `"TECHNICAL_INCIDENTS"` |
| `terraform plan` fails with "contacts: `notification_category_subscriptions` must contain at least one category per entry" | An entry supplied an empty list `[]` | Supply at least one legal category — a contact subscribed to zero categories receives nothing |
| `terraform plan` fails with "contacts: every entry's `parent` must be `organizations/{organization_id}`..." | `parent` was supplied in the wrong format (e.g. a bare project id, or the `//cloudresourcemanager.googleapis.com/...` full-resource-name form used by `terraform-google-tag-bindings`) | Use the plain `organizations/{id}`, `folders/{id}`, or `projects/{id}` form — no `//` prefix, unlike this module's tag-bindings sibling |
| `terraform apply` fails to destroy/replace a contact, citing `deletion_policy` | That entry's `deletion_policy` was set to `"PREVENT"` | Set `deletion_policy = "DELETE"` explicitly for that entry, then re-apply |
| A contact registered on a folder doesn't seem to receive project-level notices (or vice versa) | Essential Contacts scope does not inherit up or down | Register a separate contact entry explicitly at each scope (organization/folder/project) that needs one |
| `terraform validate` fails with "Unsupported argument: labels" | Caller copied a `labels` block pattern from another module | Remove it — `google_essential_contacts_contact` has no `labels` argument; see 🧠 Architecture Notes |
| Apply is rejected citing the applying principal lacks permission | Missing `roles/essentialcontacts.admin` (or an ancestor-scoped equivalent) on the target `parent` | Grant the role via `terraform-google-project-iam-bindings` (or the org/folder-scoped equivalent) before applying this module |

---

## 🔗 Related Docs

- [`google_essential_contacts_contact` resource docs](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/essential_contacts_contact)
- [Essential Contacts REST API reference](https://docs.cloud.google.com/resource-manager/docs/reference/essentialcontacts/rest/v1/folders.contacts)
- [Manage Essential Contacts (Google Cloud how-to guide)](https://docs.cloud.google.com/resource-manager/docs/manage-essential-contacts)
- Sibling modules: `terraform-google-folder`, `terraform-google-monitoring-alert-policy` (a distinct, Cloud-Monitoring-specific notification channel — not a substitute for this module)
- This module's [`SCOPE.md`](./SCOPE.md)
