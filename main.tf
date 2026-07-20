# Aggregation module — no keystone `this`. Every resource is named by role: `contact`.
#
# One google_essential_contacts_contact per var.contacts entry. Additive only — creating a
# contact never affects any other contact already registered at the same or a different `parent`
# scope. This module never creates the organization/folder/project it registers a contact
# against (a caller-supplied resource name in `parent`; see SCOPE.md) — Essential Contacts is
# Google Cloud's own out-of-band notification channel (billing, security, technical, legal,
# product updates), distinct from terraform-google-monitoring-alert-policy's `notification_channels`
# (which route Cloud Monitoring alerting, not GCP-initiated account/service notices).
#
# CALLER CAVEAT (from the live provider docs, carried forward from SCOPE.md/providers.tf): if the
# caller's `google` provider block uses User ADCs, it must set `billing_project` and
# `user_project_override = true`, or this resource's API calls return a 403.
resource "google_essential_contacts_contact" "contact" {
 for_each = var.contacts

 parent = each.value.parent
 email = each.value.email
 language_tag = each.value.language_tag
 notification_category_subscriptions = each.value.notification_category_subscriptions
 deletion_policy = each.value.deletion_policy

 dynamic "timeouts" {
 for_each = var.timeouts != null ? [var.timeouts]: []
 content {
 create = try(timeouts.value.create, null)
 update = try(timeouts.value.update, null)
 delete = try(timeouts.value.delete, null)
 }
 }
}
