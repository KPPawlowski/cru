import 'dart:convert';
import 'dart:math';

import 'package:cru_mobile/api/cru_client.dart';
import 'package:cru_mobile/api/cru_exceptions.dart';
import 'package:cru_mobile/models/contract.dart';
import 'package:cru_mobile/models/search_criteria.dart';
import 'package:cru_mobile/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const summaryPagePayload = {
  'content': [
    {
      'idUmowy': '0011f69c-04c5-4d58-94a3-b6977bbfab1f',
      'nazwa': 'UNIWERSYTET ŁÓDZKI',
      'regon': '000001287',
      'dataZawarciaUmowy': '14.11.2026',
      'dataZakonczeniaUmowy': null,
      'wartoscPrzedmiotuUmowy': 1000,
      'przedmiotUmowy': 'Przygotowanie materiałów',
      'statusUmowy': 'Aktywna',
    },
    {
      'idUmowy': '0074aca3-6475-4175-964d-d6755dbdda5e',
      'nazwa': 'UNIWERSYTET IM. ADAMA MICKIEWICZA W POZNANIU',
      'regon': '000001293',
      'dataZawarciaUmowy': '25.08.2026',
      'dataZakonczeniaUmowy': '28.11.2026',
      'wartoscPrzedmiotuUmowy': 219.8,
      'przedmiotUmowy': 'Opieka nad studentką',
      'statusUmowy': 'Nieaktywna',
    },
  ],
  'totalElements': 4361,
  'totalMatchingElements': 4361,
  'offset': 0,
  'limit': 2,
};

const agreementDetailPayload = {
  'idUmowy': '0011f69c-04c5-4d58-94a3-b6977bbfab1f',
  'podstawoweDane': {
    'statusUmowy': 'Aktywna',
    'numerUmowy': 'UZ/306/219/11/2026',
    'brakNumeruUmowy': false,
    'dataZawarciaUmowy': '14.11.2026',
    'dataZakonczeniaUmowy': null,
  },
  'okresObowiazywania': {
    'umowaNaCzasNieoznaczony': false,
    'okres': '2 dni',
  },
  'szczegolyUmowy': {
    'przedmiotUmowy': 'Przygotowanie materiałów oraz wygłoszenie wykładu',
    'niejawnoscPrzedmiotu': null,
    'wartoscPrzedmiotu': 1000,
    'niejawnoscWartosciPrzedmiotu': null,
    'opisWartosciPrzedmiotu': null,
  },
  'stronyUmowy': [
    {
      'kraj': 'Polska',
      'rodzaj': 'JSFP',
      'nazwa': 'UNIWERSYTET ŁÓDZKI',
      'nip': '7240003243',
      'regon': '000001287',
      'imie': null,
      'nazwisko': null,
      'czyKonsorcjum': null,
      'daneAdresowe': {
        'ulica': 'ul. Prezydenta Gabriela Narutowicza',
        'numerNieruchomosci': '68',
        'numerLokalu': null,
        'wojewodztwo': 'ŁÓDZKIE',
        'powiat': 'Łódź',
        'gminaMiastoDzielnica': 'Łódź-Śródmieście',
        'miejscowosc': 'Łódź',
        'kodPocztowy': '90-136',
      },
      'niejawnoscStrony': null,
    },
    {
      'kraj': 'Polska',
      'rodzaj': 'Osoba fizyczna',
      'nazwa': null,
      'nip': null,
      'regon': null,
      'imie': 'Dariusz',
      'nazwisko': 'Makowski',
      'czyKonsorcjum': false,
      'daneAdresowe': null,
      'niejawnoscStrony': null,
    },
  ],
  'finansowanaZeSrodkow': false,
  'zmianyUmowy': [],
  'dataPublikacji': '28.11.2026',
  'dataPublikacjiOstatniejZmiany': null,
};

void main() {
  group('CruSearchCriteria', () {
    test('builds nested API sections and normalizes IDs, dates and amounts',
        () {
      const criteria = CruSearchCriteria(
        przedmiotUmowy: '  materiały ',
        statusUmowy: 'Aktywna',
        nip: '724-000-32-43',
        wartoscOd: '1 000,50',
        wartoscDo: '2000',
        dataZawarciaOd: '01.07.2026',
        jsfpRegon: '000 001 287',
        jsfpWojewodztwo: 'ŁÓDZKIE',
        wykonawcaNip: '787-000-10-85',
        numerUmowy: 'UZ/306/219/11/2026',
      );

      expect(criteria.toApiBody(), {
        'menuGlowne': {
          'nip': '7240003243',
          'przedmiotUmowy': 'materiały',
          'statusUmowy': 'Aktywna',
          'wartoscOd': 1000.5,
          'wartoscDo': 2000,
          'dataZawarciaOd': '2026-07-01',
        },
        'jsfp': {
          'regon': '000001287',
          'wojewodztwo': 'ŁÓDZKIE',
        },
        'inneStronyUmowy': {
          'nip': '7870001085',
        },
        'daneUmowy': {
          'numerUmowy': 'UZ/306/219/11/2026',
        },
      });
    });

    test('empty criteria keeps empty menuGlowne only', () {
      const criteria = CruSearchCriteria();
      expect(criteria.toApiBody(), {'menuGlowne': {}});
      expect(criteria.isEmpty, isTrue);
    });

    test('withoutTag removes selected filter only', () {
      const criteria = CruSearchCriteria(
        przedmiotUmowy: 'materiały',
        statusUmowy: 'Aktywna',
      );
      final next = criteria.withoutTag('przedmiotUmowy');
      expect(next.przedmiotUmowy, isNull);
      expect(next.statusUmowy, 'Aktywna');
    });
  });

  group('Contract & Party models', () {
    test('parses summary and merges full details', () {
      final contentList = summaryPagePayload['content']! as List<dynamic>;
      final summary = Contract.fromSummaryJson(
        contentList[0] as Map<String, dynamic>,
      );
      expect(summary.idUmowy, '0011f69c-04c5-4d58-94a3-b6977bbfab1f');
      expect(summary.nazwa, 'UNIWERSYTET ŁÓDZKI');
      expect(summary.dataZawarciaUmowy, DateTime(2026, 11, 14));
      expect(summary.wartoscPrzedmiotuUmowy, 1000);
      expect(summary.loaded, isFalse);

      final detailed = summary.mergeDetailJson(
        Map<String, dynamic>.from(agreementDetailPayload),
      );
      expect(detailed.loaded, isTrue);
      expect(detailed.numerUmowy, 'UZ/306/219/11/2026');
      expect(detailed.okresObowiazywania, '2 dni');
      expect(detailed.dataPublikacji, DateTime(2026, 11, 28));
      expect(detailed.jednostka?.displayName, 'UNIWERSYTET ŁÓDZKI');
      expect(detailed.jednostka?.adres?.miejscowosc, 'Łódź');
      expect(detailed.kontrahent?.displayName, 'Dariusz Makowski');
    });
  });

  group('CruApiClient', () {
    test('search sends POST with query params and parses response', () async {
      late Uri capturedUri;
      late Map<String, dynamic> capturedBody;

      final mockClient = MockClient((request) async {
        capturedUri = request.url;
        capturedBody =
            jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response.bytes(
          utf8.encode(jsonEncode(summaryPagePayload)),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final api = CruApiClient(
        httpClient: mockClient,
        minRequestInterval: Duration.zero,
      );
      final result = await api.search(
        const CruSearchCriteria(jsfpRegon: '000001287'),
        limit: 100, // obcięte do 50
        offset: 0,
      );

      expect(capturedUri.path, '/api-dp/v1/agreements/search');
      expect(capturedUri.queryParameters, {'offset': '0', 'limit': '50'});
      expect(capturedBody['jsfp'], {'regon': '000001287'});
      expect(result.contracts.length, 2);
      expect(result.totalMatchingElements, 4361);
      api.dispose();
    });

    test('retries on HTTP 429 and succeeds on next attempt', () async {
      var calls = 0;
      final mockClient = MockClient((request) async {
        calls++;
        if (calls == 1) {
          return http.Response.bytes(
            utf8.encode(jsonEncode({'message': 'Przekroczono limit żądań'})),
            429,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response.bytes(
          utf8.encode(jsonEncode(agreementDetailPayload)),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final api = CruApiClient(
        httpClient: mockClient,
        minRequestInterval: Duration.zero,
        backoffFactor: Duration.zero,
        random: Random(0),
        sleepFn: (_) async {},
      );
      final contract =
          await api.getAgreement('0011f69c-04c5-4d58-94a3-b6977bbfab1f');

      expect(calls, 2);
      expect(contract.loaded, isTrue);
      expect(contract.numerUmowy, 'UZ/306/219/11/2026');
    });

    test('detects rate limit message inside HTTP 200 response', () async {
      var calls = 0;
      final mockClient = MockClient((request) async {
        calls++;
        return http.Response.bytes(
          utf8.encode(jsonEncode({'message': 'Przekroczono limit zapytań'})),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final api = CruApiClient(
        httpClient: mockClient,
        maxRetries: 1,
        minRequestInterval: Duration.zero,
        backoffFactor: Duration.zero,
        sleepFn: (_) async {},
      );

      await expectLater(
        () => api.search(const CruSearchCriteria()),
        throwsA(isA<CruRateLimitException>()),
      );
      expect(calls, 2);
    });

    test('throws CruNotFoundException on 404 without retrying', () async {
      var calls = 0;
      final mockClient = MockClient((request) async {
        calls++;
        return http.Response(jsonEncode({'message': 'Not found'}), 404);
      });

      final api = CruApiClient(
        httpClient: mockClient,
        minRequestInterval: Duration.zero,
        sleepFn: (_) async {},
      );

      await expectLater(
        () => api.getAgreement('missing-id'),
        throwsA(isA<CruNotFoundException>()),
      );
      expect(calls, 1);
    });
  });

  group('Formatters', () {
    test('formats PLN amounts and dates cleanly', () {
      expect(formatPln(1000), '1\u00A0000 zł');
      expect(formatPln(219.8), '219,80 zł');
      expect(formatPln(1234567.5), '1\u00A0234\u00A0567,50 zł');
      expect(formatDatePl(DateTime(2026, 11, 14)), '14.11.2026');
      expect(formatCount(4361), '4\u00A0361');
    });
  });
}
