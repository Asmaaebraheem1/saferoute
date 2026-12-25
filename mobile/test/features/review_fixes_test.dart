import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:saferoute/core/localization/app_localizations.dart';
import 'package:saferoute/core/network/api_client.dart';
import 'package:saferoute/features/emergency/domain/emergency_contact.dart';
import 'package:saferoute/features/trips/data/trips_repository.dart';

class _Api extends Mock implements ApiClient {}

void main() {
  group('EmergencyContact', () {
    test('defaults localize names and relations in both languages', () {
      const en = AppLocalizations(Locale('en'));
      const ar = AppLocalizations(Locale('ar'));
      expect(defaultSosContacts.first.displayName(en), 'Mum');
      expect(defaultSosContacts.first.subtitle(en), 'Family');
      expect(defaultSosContacts.last.displayName(ar), 'أحمد');
      expect(defaultSosContacts.last.subtitle(ar), 'الأخ');
    });

    test('round-trips added contacts and skips malformed entries', () {
      final contacts = [
        ...defaultSosContacts,
        const EmergencyContact(name: 'Sara', phone: '+447700900123'),
      ];
      final encoded = EmergencyContact.encodeEach(contacts);
      final decoded = EmergencyContact.decodeEach([
        ...encoded,
        'not json',
        '{"name": ""}',
      ]);
      expect(decoded.length, 3);
      expect(decoded.last.name, 'Sara');
      expect(decoded.last.phone, '+447700900123');
      expect(decoded.last.nameKey, isNull);
    });
  });

  test('TripsRepository.list reads every page until a short page', () async {
    final api = _Api();
    final requested = <int>[];
    when(() => api.get('/trips', query: any(named: 'query'))).thenAnswer((
      invocation,
    ) async {
      final query = invocation.namedArguments[#query] as Map<String, dynamic>;
      expect(query['per_page'], 50);
      final page = query['page'] as int;
      requested.add(page);
      final count = page == 1 ? 50 : 3;
      final start = page == 1 ? 0 : 50;
      return [
        for (var i = 0; i < count; i++)
          <String, dynamic>{
            'id': start + i + 1,
            'status': 'planned',
            'transport_mode': 'car',
            'risk_score': 10,
            'risk_band': 'safe',
            'distance_km': 2.0,
            'hotspots_passed': 0,
          }
      ];
    });

    final trips = await TripsRepository(api: api).list();

    expect(requested, [1, 2]);
    expect(trips.length, 53);
    expect(trips.first.id, 1);
    expect(trips.last.id, 53);
  });
}
