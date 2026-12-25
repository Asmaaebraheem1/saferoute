import 'dart:convert';

import '../../../core/localization/app_localizations.dart';

/// A trusted person the SOS flow notifies. Defaults carry localization keys so
/// they follow the app language; user-added contacts store their real name and
/// phone number in [Preferences].
class EmergencyContact {
  const EmergencyContact({
    this.name = '',
    this.phone = '',
    this.nameKey,
    this.relationKey,
  });

  final String name;
  final String phone;
  final String? nameKey;
  final String? relationKey;

  String displayName(AppLocalizations l) =>
      nameKey != null ? l.t(nameKey!) : name;

  String subtitle(AppLocalizations l) {
    if (phone.trim().isNotEmpty) return phone.trim();
    if (relationKey != null) return l.t(relationKey!);
    return '';
  }

  Map<String, dynamic> toJson() => {
        if (name.isNotEmpty) 'name': name,
        if (phone.isNotEmpty) 'phone': phone,
        if (nameKey != null) 'name_key': nameKey,
        if (relationKey != null) 'relation_key': relationKey,
      };

  factory EmergencyContact.fromJson(Map<String, dynamic> json) {
    return EmergencyContact(
      name: (json['name'] as String?) ?? '',
      phone: (json['phone'] as String?) ?? '',
      nameKey: json['name_key'] as String?,
      relationKey: json['relation_key'] as String?,
    );
  }

  static List<String> encodeEach(List<EmergencyContact> contacts) =>
      contacts.map((c) => jsonEncode(c.toJson())).toList();

  static List<EmergencyContact> decodeEach(List<String> raw) {
    final contacts = <EmergencyContact>[];
    for (final item in raw) {
      try {
        final decoded = jsonDecode(item);
        if (decoded is Map) {
          final contact = EmergencyContact.fromJson(
            decoded.cast<String, dynamic>(),
          );
          if (contact.name.isNotEmpty || contact.nameKey != null) {
            contacts.add(contact);
          }
        }
      } catch (_) {
        // Skip malformed entries instead of breaking the SOS page.
      }
    }
    return contacts;
  }
}

const defaultSosContacts = <EmergencyContact>[
  EmergencyContact(
      nameKey: 'sos.contact.mum', relationKey: 'sos.contact.family'),
  EmergencyContact(
    nameKey: 'sos.contact.ahmed',
    relationKey: 'sos.contact.brother',
  ),
];
