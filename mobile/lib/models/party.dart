/// Model strony umowy (jednostka JSFP lub kontrahent) z API CRU.
library;

import 'address.dart';

class Party {
  const Party({
    this.kraj,
    this.rodzaj,
    this.nazwa,
    this.nip,
    this.regon,
    this.imie,
    this.nazwisko,
    this.czyKonsorcjum,
    this.adres,
    this.niejawnoscStrony,
  });

  final String? kraj;
  final String? rodzaj;
  final String? nazwa;
  final String? nip;
  final String? regon;
  final String? imie;
  final String? nazwisko;
  final bool? czyKonsorcjum;
  final Address? adres;
  final String? niejawnoscStrony;

  bool get isJsfp => (rodzaj ?? '').toUpperCase() == 'JSFP';

  String get displayName {
    if (nazwa != null && nazwa!.isNotEmpty) {
      return nazwa!;
    }
    final person = [imie, nazwisko]
        .where((part) => part != null && part.trim().isNotEmpty)
        .join(' ');
    return person.isNotEmpty ? person : '(brak danych)';
  }

  static Party fromJson(Map<String, dynamic> json) {
    return Party(
      kraj: _str(json['kraj']),
      rodzaj: _str(json['rodzaj']),
      nazwa: _str(json['nazwa']),
      nip: _str(json['nip']),
      regon: _str(json['regon']),
      imie: _str(json['imie']),
      nazwisko: _str(json['nazwisko']),
      czyKonsorcjum: json['czyKonsorcjum'] is bool
          ? json['czyKonsorcjum'] as bool
          : null,
      adres: Address.fromJson(
        json['daneAdresowe'] is Map<String, dynamic>
            ? json['daneAdresowe'] as Map<String, dynamic>
            : null,
      ),
      niejawnoscStrony: _str(json['niejawnoscStrony']),
    );
  }

  static List<Party> listFromJson(dynamic rawList) {
    if (rawList is! List) return const [];
    return rawList
        .whereType<Map<String, dynamic>>()
        .map(Party.fromJson)
        .toList();
  }

  Map<String, dynamic> toJson() => {
        'kraj': kraj,
        'rodzaj': rodzaj,
        'nazwa': nazwa,
        'nip': nip,
        'regon': regon,
        'imie': imie,
        'nazwisko': nazwisko,
        'czyKonsorcjum': czyKonsorcjum,
        'daneAdresowe': adres?.toJson(),
        'niejawnoscStrony': niejawnoscStrony,
      };
}

String? _str(dynamic value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}
