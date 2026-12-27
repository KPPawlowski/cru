/// Modele umowy (streszczenie z listy wyników oraz pełne szczegóły po GET /agreement/{id}).
library;

import 'party.dart';

DateTime? parseCruDate(dynamic value) {
  if (value == null) return null;
  final text = value.toString().trim();
  if (text.isEmpty) return null;

  // Format DD.MM.YYYY zwracany przez API CRU
  final dotMatch = RegExp(r'^(\d{2})\.(\d{2})\.(\d{4})$').firstMatch(text);
  if (dotMatch != null) {
    final day = int.parse(dotMatch.group(1)!);
    final month = int.parse(dotMatch.group(2)!);
    final year = int.parse(dotMatch.group(3)!);
    final dt = DateTime(year, month, day);
    if (dt.year == year && dt.month == month && dt.day == day) {
      return dt;
    }
    return null;
  }

  // Format ISO YYYY-MM-DD
  final isoMatch = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(text);
  if (isoMatch != null) {
    final year = int.parse(isoMatch.group(1)!);
    final month = int.parse(isoMatch.group(2)!);
    final day = int.parse(isoMatch.group(3)!);
    final dt = DateTime(year, month, day);
    if (dt.year == year && dt.month == month && dt.day == day) {
      return dt;
    }
  }
  return null;
}

double? parseCruAmount(dynamic value) {
  if (value == null || value is bool) return null;
  if (value is num) {
    final d = value.toDouble();
    return d.isFinite ? d : null;
  }
  final cleaned = value
      .toString()
      .replaceAll('\u00A0', '')
      .replaceAll(' ', '')
      .replaceAll(',', '.')
      .trim();
  if (cleaned.isEmpty) return null;
  final parsed = double.tryParse(cleaned);
  if (parsed == null || !parsed.isFinite) return null;
  return parsed;
}

class Contract {
  const Contract({
    required this.idUmowy,
    this.nazwa,
    this.regon,
    this.dataZawarciaUmowy,
    this.dataZakonczeniaUmowy,
    this.wartoscPrzedmiotuUmowy,
    this.przedmiotUmowy,
    this.statusUmowy,
    this.loaded = false,
    this.numerUmowy,
    this.brakNumeruUmowy,
    this.umowaNaCzasNieoznaczony,
    this.okresObowiazywania,
    this.wartoscPrzedmiotu,
    this.opisWartosciPrzedmiotu,
    this.niejawnoscPrzedmiotu,
    this.niejawnoscWartosciPrzedmiotu,
    this.stronyUmowy = const [],
    this.finansowanaZeSrodkowPublicznych,
    this.zmianyUmowy = const [],
    this.dataPublikacji,
    this.dataPublikacjiOstatniejZmiany,
    this.raw = const {},
  });

  final String idUmowy;
  final String? nazwa;
  final String? regon;
  final DateTime? dataZawarciaUmowy;
  final DateTime? dataZakonczeniaUmowy;
  final double? wartoscPrzedmiotuUmowy;
  final String? przedmiotUmowy;
  final String? statusUmowy;

  final bool loaded;
  final String? numerUmowy;
  final bool? brakNumeruUmowy;
  final bool? umowaNaCzasNieoznaczony;
  final String? okresObowiazywania;
  final double? wartoscPrzedmiotu;
  final String? opisWartosciPrzedmiotu;
  final String? niejawnoscPrzedmiotu;
  final String? niejawnoscWartosciPrzedmiotu;
  final List<Party> stronyUmowy;
  final bool? finansowanaZeSrodkowPublicznych;
  final List<Map<String, dynamic>> zmianyUmowy;
  final DateTime? dataPublikacji;
  final DateTime? dataPublikacjiOstatniejZmiany;
  final Map<String, dynamic> raw;

  List<Party> get jednostki =>
      stronyUmowy.where((p) => p.isJsfp).toList(growable: false);

  Party? get jednostka => jednostki.isNotEmpty ? jednostki.first : null;

  List<Party> get kontrahenci =>
      stronyUmowy.where((p) => !p.isJsfp).toList(growable: false);

  Party? get kontrahent => kontrahenci.isNotEmpty ? kontrahenci.first : null;

  double? get effectiveAmount => wartoscPrzedmiotu ?? wartoscPrzedmiotuUmowy;

  bool get isActive => (statusUmowy ?? '').toLowerCase() == 'aktywna';

  static Contract fromSummaryJson(Map<String, dynamic> json) {
    return Contract(
      idUmowy: (json['idUmowy'] ?? '').toString(),
      nazwa: _str(json['nazwa']),
      regon: _str(json['regon']),
      dataZawarciaUmowy: parseCruDate(json['dataZawarciaUmowy']),
      dataZakonczeniaUmowy: parseCruDate(json['dataZakonczeniaUmowy']),
      wartoscPrzedmiotuUmowy: parseCruAmount(json['wartoscPrzedmiotuUmowy']),
      przedmiotUmowy: _str(json['przedmiotUmowy']),
      statusUmowy: _str(json['statusUmowy']),
      loaded: false,
      raw: Map<String, dynamic>.from(json),
    );
  }

  Contract mergeDetailJson(Map<String, dynamic> data) {
    final podstawowe = data['podstawoweDane'] is Map<String, dynamic>
        ? data['podstawoweDane'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final okres = data['okresObowiazywania'] is Map<String, dynamic>
        ? data['okresObowiazywania'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final szczegoly = data['szczegolyUmowy'] is Map<String, dynamic>
        ? data['szczegolyUmowy'] as Map<String, dynamic>
        : const <String, dynamic>{};

    final parties = Party.listFromJson(data['stronyUmowy']);
    final firstJsfp = parties.where((p) => p.isJsfp).firstOrNull;
    final detailedAmount = parseCruAmount(szczegoly['wartoscPrzedmiotu']);
    final rawChanges = data['zmianyUmowy'];
    final changes = rawChanges is List
        ? rawChanges.whereType<Map<String, dynamic>>().toList()
        : const <Map<String, dynamic>>[];

    return Contract(
      idUmowy: _str(data['idUmowy']) ?? idUmowy,
      nazwa: nazwa ?? firstJsfp?.nazwa,
      regon: regon ?? firstJsfp?.regon,
      dataZawarciaUmowy:
          parseCruDate(podstawowe['dataZawarciaUmowy']) ?? dataZawarciaUmowy,
      dataZakonczeniaUmowy: parseCruDate(podstawowe['dataZakonczeniaUmowy']) ??
          dataZakonczeniaUmowy,
      wartoscPrzedmiotuUmowy: detailedAmount ?? wartoscPrzedmiotuUmowy,
      przedmiotUmowy: _str(szczegoly['przedmiotUmowy']) ?? przedmiotUmowy,
      statusUmowy: _str(podstawowe['statusUmowy']) ?? statusUmowy,
      loaded: true,
      numerUmowy: _str(podstawowe['numerUmowy']),
      brakNumeruUmowy: podstawowe['brakNumeruUmowy'] is bool
          ? podstawowe['brakNumeruUmowy'] as bool
          : null,
      umowaNaCzasNieoznaczony: okres['umowaNaCzasNieoznaczony'] is bool
          ? okres['umowaNaCzasNieoznaczony'] as bool
          : null,
      okresObowiazywania: _str(okres['okres']),
      wartoscPrzedmiotu: detailedAmount,
      opisWartosciPrzedmiotu: _str(szczegoly['opisWartosciPrzedmiotu']),
      niejawnoscPrzedmiotu: _str(szczegoly['niejawnoscPrzedmiotu']),
      niejawnoscWartosciPrzedmiotu:
          _str(szczegoly['niejawnoscWartosciPrzedmiotu']),
      stronyUmowy: parties,
      finansowanaZeSrodkowPublicznych: data['finansowanaZeSrodkow'] is bool
          ? data['finansowanaZeSrodkow'] as bool
          : null,
      zmianyUmowy: changes,
      dataPublikacji: parseCruDate(data['dataPublikacji']),
      dataPublikacjiOstatniejZmiany:
          parseCruDate(data['dataPublikacjiOstatniejZmiany']),
      raw: Map<String, dynamic>.from(data),
    );
  }

  static Contract fromDetailJson(Map<String, dynamic> data) {
    final id = (data['idUmowy'] ?? '').toString();
    return Contract(idUmowy: id).mergeDetailJson(data);
  }

  Map<String, dynamic> toSummaryJson() => {
        'idUmowy': idUmowy,
        'nazwa': nazwa,
        'regon': regon,
        'dataZawarciaUmowy': _formatIsoDate(dataZawarciaUmowy),
        'dataZakonczeniaUmowy': _formatIsoDate(dataZakonczeniaUmowy),
        'wartoscPrzedmiotuUmowy': effectiveAmount,
        'przedmiotUmowy': przedmiotUmowy,
        'statusUmowy': statusUmowy,
      };
}

class SearchPageResult {
  const SearchPageResult({
    required this.contracts,
    required this.offset,
    required this.limit,
    this.totalMatchingElements,
    this.totalElements,
  });

  final List<Contract> contracts;
  final int offset;
  final int limit;
  final int? totalMatchingElements;
  final int? totalElements;
}

String? _str(dynamic value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

String? _formatIsoDate(DateTime? dt) {
  if (dt == null) return null;
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}
