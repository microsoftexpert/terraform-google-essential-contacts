# google_essential_contacts_contact exports no self_link (confirmed against the live schema: this
# resource's only attributes beyond its arguments are `id` and `name`). `id` (format `{{name}}`,
# itself `{resourceType}/{resource_id}/contacts/{contact_id}`) is this resource family's only
# identity form — the equivalent of a self_link for composition purposes.

output "contact_ids" {
 description = "Map (keyed identically to var.contacts) of each google_essential_contacts_contact.contact entry's id (\"{resourceType}/{resource_id}/contacts/{contact_id}\" format)."
 value = { for k, v in google_essential_contacts_contact.contact: k => v.id }
}
