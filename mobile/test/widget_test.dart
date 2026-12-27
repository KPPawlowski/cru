import 'dart:convert';

import 'package:cru_mobile/api/cru_client.dart';
import 'package:cru_mobile/main.dart';
import 'package:cru_mobile/state/app_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cru_client_test.dart';

void main() {
  testWidgets('displays search results, opens details, and saves bookmark',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});

    final mockHttp = MockClient((request) async {
      if (request.url.path.endsWith('/agreements/search')) {
        return http.Response.bytes(
          utf8.encode(jsonEncode(summaryPagePayload)),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path.contains('/agreement/')) {
        return http.Response.bytes(
          utf8.encode(jsonEncode(agreementDetailPayload)),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('Not found', 404);
    });

    final apiClient = CruApiClient(
      httpClient: mockHttp,
      minRequestInterval: Duration.zero,
    );
    final appState = CruAppState(apiClient: apiClient);
    await appState.init();

    await tester.pumpWidget(CruMobileApp(appState: appState));
    await tester.pumpAndSettle();

    expect(find.text('Centralny Rejestr Umów'), findsOneWidget);
    expect(find.text('Przygotowanie materiałów'), findsOneWidget);
    expect(find.text('UNIWERSYTET ŁÓDZKI'), findsOneWidget);

    // Zapisz pierwszą umowę do zakładek
    await tester.tap(find.byIcon(Icons.bookmark_border_rounded).first);
    await tester.pumpAndSettle();
    expect(appState.favorites.length, 1);

    // Otwórz szczegóły pierwszej umowy (leniwe pobranie GET /agreement/{id})
    await tester.tap(find.text('Przygotowanie materiałów'));
    await tester.pumpAndSettle();

    expect(find.text('Szczegóły umowy'), findsOneWidget);
    expect(find.text('UZ/306/219/11/2026'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Dariusz Makowski'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Dariusz Makowski'), findsOneWidget);

    // Wróć na listę i przejdź do zakładki Zapisane
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Zapisane'));
    await tester.pumpAndSettle();

    expect(find.text('Zapisane i historia'), findsOneWidget);
    expect(find.text('Przygotowanie materiałów'), findsWidgets);

    // Przejdź do Ustawień
    await tester.tap(find.text('Ustawienia'));
    await tester.pumpAndSettle();
    expect(find.text('Konfiguracja połączenia API'), findsOneWidget);
  });
}
