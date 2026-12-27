/// Model danych adresowych strony umowy z API CRU.
library;

class Address {
  const Address({
    this.ulica,
    this.numerNieruchomosci,
    this.numerLokalu,
    this.wojewodztwo,
    this.powiat,
    this.gminaMiastoDzielnica,
    this.miejscowosc,
    this.kodPocztowy,
  });

  final String? ulica;
  final String? numerNieruchomosci;
  final String? numerLokalu;
  final String? wojewodztwo;
  final String? powiat;
  final String? gminaMiastoDzielnica;
  final String? miejscowosc;
  final String? kodPocztowy;

  static Address? fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) return null;
    return Address(
      ulica: _asString(json['ulica']),
      numerNieruchomosci: _asString(json['numerNieruchomosci']),
      numerLokalu: _asString(json['numerLokalu']),
      wojewodztwo: _asString(json['wojewodztwo']),
      powiat: _asString(json['powiat']),
      gminaMiastoDzielnica: _asString(json['gminaMiastoDzielnica']),
      miejscowosc: _asString(json['miejscowosc']),
      kodPocztowy: _asString(json['kodPocztowy']),
    );
  }

  Map<String, dynamic> toJson() => {
        'ulica': ulica,
        'numerNieruchomosci': numerNieruchomosci,
        'numerLokalu': numerLokalu,
        'wojewodztwo': wojewodztwo,
        'powiat': powiat,
        'gminaMiastoDzielnica': gminaMiastoDzielnica,
        'miejscowosc': miejscowosc,
        'kodPocztowy': kodPocztowy,
      };

  String get formattedLine {
    final streetParts = <String>[];
    if (ulica != null && ulica!.isNotEmpty) {
      streetParts.add(ulica!);
    }
    if (numerNieruchomosci != null && numerNieruchomosci!.isNotEmpty) {
      final num = numerLokalu != null && numerLokalu!.isNotEmpty
          ? '$numerNieruchomosci/$numerLokalu'
          : numerNieruchomosci!;
      streetParts.add(num);
    } else if (numerLokalu != null && numerLokalu!.isNotEmpty) {
      streetParts.add('lok. $numerLokalu');
    }

    final cityParts = <String>[];
    if (kodPocztowy != null && kodPocztowy!.isNotEmpty) {
      cityParts.add(kodPocztowy!);
    }
    if (miejscowosc != null && miejscowosc!.isNotEmpty) {
      cityParts.add(miejscowosc!);
    }

    final lines = <String>[];
    if (streetParts.isNotEmpty) lines.add(streetParts.join(' '));
    if (cityParts.isNotEmpty) lines.add(cityParts.join(' '));
    return lines.join(', ');
  }

  String? get regionLine {
    final parts = <String>[];
    if (gminaMiastoDzielnica != null && gminaMiastoDzielnica!.isNotEmpty) {
      parts.add('gm. $gminaMiastoDzielnica');
    }
    if (powiat != null && powiat!.isNotEmpty) {
      parts.add('pow. $powiat');
    }
    if (wojewodztwo != null && wojewodztwo!.isNotEmpty) {
      parts.add('woj. $wojewodztwo');
    }
    return parts.isEmpty ? null : parts.join(', ');
  }
}

String? _asString(dynamic value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}
