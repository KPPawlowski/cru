/// Kryteria wyszukiwania umów w API CRU (odpowiednik CRUSearch).
library;

class CruFilterTag {
  const CruFilterTag({
    required this.key,
    required this.label,
  });

  final String key;
  final String label;
}

class CruSearchCriteria {
  const CruSearchCriteria({
    // menuGlowne (dowolna strona i parametry umowy)
    this.przedmiotUmowy,
    this.statusUmowy,
    this.regon,
    this.nip,
    this.nazwa,
    this.wartoscOd,
    this.wartoscDo,
    this.dataZawarciaOd,
    this.dataZawarciaDo,
    this.dataPublikacjiOd,
    this.dataPublikacjiDo,
    this.dataZmianyOd,
    this.dataZmianyDo,
    // jsfp (tylko jednostka zamawiająca)
    this.jsfpNazwa,
    this.jsfpRegon,
    this.jsfpNip,
    this.jsfpWojewodztwo,
    this.jsfpPowiat,
    this.jsfpGmina,
    this.jsfpMiejscowosc,
    this.jsfpKodPocztowy,
    // inneStronyUmowy (tylko kontrahent / wykonawca)
    this.wykonawcaNazwa,
    this.wykonawcaNip,
    this.wykonawcaRegon,
    this.wykonawcaRodzaj,
    this.wykonawcaImie,
    this.wykonawcaNazwisko,
    // daneUmowy
    this.numerUmowy,
  });

  final String? przedmiotUmowy;
  final String? statusUmowy;
  final String? regon;
  final String? nip;
  final String? nazwa;
  final String? wartoscOd;
  final String? wartoscDo;
  final String? dataZawarciaOd;
  final String? dataZawarciaDo;
  final String? dataPublikacjiOd;
  final String? dataPublikacjiDo;
  final String? dataZmianyOd;
  final String? dataZmianyDo;

  final String? jsfpNazwa;
  final String? jsfpRegon;
  final String? jsfpNip;
  final String? jsfpWojewodztwo;
  final String? jsfpPowiat;
  final String? jsfpGmina;
  final String? jsfpMiejscowosc;
  final String? jsfpKodPocztowy;

  final String? wykonawcaNazwa;
  final String? wykonawcaNip;
  final String? wykonawcaRegon;
  final String? wykonawcaRodzaj;
  final String? wykonawcaImie;
  final String? wykonawcaNazwisko;

  final String? numerUmowy;

  static const List<String> wojewodztwa = [
    'DOLNOŚLĄSKIE',
    'KUJAWSKO-POMORSKIE',
    'LUBELSKIE',
    'LUBUSKIE',
    'ŁÓDZKIE',
    'MAŁOPOLSKIE',
    'MAZOWIECKIE',
    'OPOLSKIE',
    'PODKARPACKIE',
    'PODLASKIE',
    'POMORSKIE',
    'ŚLĄSKIE',
    'ŚWIĘTOKRZYSKIE',
    'WARMIŃSKO-MAZURSKIE',
    'WIELKOPOLSKIE',
    'ZACHODNIOPOMORSKIE',
  ];

  static String? normalizeText(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String? normalizeId(String? value) {
    if (value == null) return null;
    final cleaned = value.trim().replaceAll('-', '').replaceAll(' ', '');
    return cleaned.isEmpty ? null : cleaned;
  }

  static String? normalizeDate(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;

    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(trimmed)) {
      return trimmed;
    }
    final dotMatch =
        RegExp(r'^(\d{2})\.(\d{2})\.(\d{4})$').firstMatch(trimmed);
    if (dotMatch != null) {
      return '${dotMatch.group(3)}-${dotMatch.group(2)}-${dotMatch.group(1)}';
    }
    throw FormatException(
      'Nieprawidłowy format daty "$trimmed". Użyj RRRR-MM-DD lub DD.MM.RRRR.',
    );
  }

  static num? normalizeNumber(String? value) {
    if (value == null) return null;
    final cleaned = value
        .replaceAll('\u00A0', '')
        .replaceAll(' ', '')
        .replaceAll(',', '.')
        .trim();
    if (cleaned.isEmpty) return null;
    final parsed = double.tryParse(cleaned);
    if (parsed == null || !parsed.isFinite) {
      throw FormatException('Nieprawidłowa kwota "$value".');
    }
    if (parsed == parsed.roundToDouble()) {
      return parsed.toInt();
    }
    return parsed;
  }

  Map<String, dynamic> toApiBody() {
    final menuGlowne = <String, dynamic>{};
    void putText(Map<String, dynamic> target, String key, String? val) {
      final norm = normalizeText(val);
      if (norm != null) target[key] = norm;
    }

    void putId(Map<String, dynamic> target, String key, String? val) {
      final norm = normalizeId(val);
      if (norm != null) target[key] = norm;
    }

    void putDate(Map<String, dynamic> target, String key, String? val) {
      final norm = normalizeDate(val);
      if (norm != null) target[key] = norm;
    }

    void putNumber(Map<String, dynamic> target, String key, String? val) {
      final norm = normalizeNumber(val);
      if (norm != null) target[key] = norm;
    }

    putId(menuGlowne, 'regon', regon);
    putId(menuGlowne, 'nip', nip);
    putText(menuGlowne, 'nazwa', nazwa);
    putText(menuGlowne, 'przedmiotUmowy', przedmiotUmowy);
    putText(menuGlowne, 'statusUmowy', statusUmowy);
    putNumber(menuGlowne, 'wartoscOd', wartoscOd);
    putNumber(menuGlowne, 'wartoscDo', wartoscDo);
    putDate(menuGlowne, 'dataZawarciaOd', dataZawarciaOd);
    putDate(menuGlowne, 'dataZawarciaDo', dataZawarciaDo);
    putDate(menuGlowne, 'dataZmianyOd', dataZmianyOd);
    putDate(menuGlowne, 'dataZmianyDo', dataZmianyDo);
    putDate(menuGlowne, 'dataPublikacjiOd', dataPublikacjiOd);
    putDate(menuGlowne, 'dataPublikacjiDo', dataPublikacjiDo);

    final jsfp = <String, dynamic>{};
    putText(jsfp, 'nazwa', jsfpNazwa);
    putId(jsfp, 'regon', jsfpRegon);
    putId(jsfp, 'nip', jsfpNip);
    putText(jsfp, 'wojewodztwo', jsfpWojewodztwo);
    putText(jsfp, 'powiat', jsfpPowiat);
    putText(jsfp, 'gmina', jsfpGmina);
    putText(jsfp, 'miejscowosc', jsfpMiejscowosc);
    putText(jsfp, 'kodPocztowy', jsfpKodPocztowy);

    final inneStrony = <String, dynamic>{};
    putText(inneStrony, 'nazwa', wykonawcaNazwa);
    putId(inneStrony, 'nip', wykonawcaNip);
    putId(inneStrony, 'regon', wykonawcaRegon);
    putText(inneStrony, 'rodzaj', wykonawcaRodzaj);
    putText(inneStrony, 'imie', wykonawcaImie);
    putText(inneStrony, 'nazwisko', wykonawcaNazwisko);

    final daneUmowy = <String, dynamic>{};
    putText(daneUmowy, 'numerUmowy', numerUmowy);

    final body = <String, dynamic>{'menuGlowne': menuGlowne};
    if (jsfp.isNotEmpty) body['jsfp'] = jsfp;
    if (inneStrony.isNotEmpty) body['inneStronyUmowy'] = inneStrony;
    if (daneUmowy.isNotEmpty) body['daneUmowy'] = daneUmowy;
    return body;
  }

  List<CruFilterTag> get activeTags {
    final tags = <CruFilterTag>[];
    void addIf(String key, String prefix, String? value) {
      final norm = normalizeText(value);
      if (norm != null) {
        tags.add(CruFilterTag(key: key, label: '$prefix: $norm'));
      }
    }

    addIf('przedmiotUmowy', 'Przedmiot', przedmiotUmowy);
    addIf('statusUmowy', 'Status', statusUmowy);
    addIf('regon', 'REGON', regon);
    addIf('nip', 'NIP', nip);
    addIf('nazwa', 'Strona', nazwa);
    addIf('wartoscOd', 'Od zł', wartoscOd);
    addIf('wartoscDo', 'Do zł', wartoscDo);
    addIf('dataZawarciaOd', 'Zawarto od', dataZawarciaOd);
    addIf('dataZawarciaDo', 'Zawarto do', dataZawarciaDo);
    addIf('dataPublikacjiOd', 'Publikacja od', dataPublikacjiOd);
    addIf('dataPublikacjiDo', 'Publikacja do', dataPublikacjiDo);
    addIf('dataZmianyOd', 'Zmiana od', dataZmianyOd);
    addIf('dataZmianyDo', 'Zmiana do', dataZmianyDo);
    addIf('jsfpNazwa', 'JSFP', jsfpNazwa);
    addIf('jsfpRegon', 'JSFP REGON', jsfpRegon);
    addIf('jsfpNip', 'JSFP NIP', jsfpNip);
    addIf('jsfpWojewodztwo', 'Woj.', jsfpWojewodztwo);
    addIf('jsfpPowiat', 'Powiat', jsfpPowiat);
    addIf('jsfpGmina', 'Gmina', jsfpGmina);
    addIf('jsfpMiejscowosc', 'Miejscowość', jsfpMiejscowosc);
    addIf('jsfpKodPocztowy', 'Kod poczt.', jsfpKodPocztowy);
    addIf('wykonawcaNazwa', 'Wykonawca', wykonawcaNazwa);
    addIf('wykonawcaNip', 'Wyk. NIP', wykonawcaNip);
    addIf('wykonawcaRegon', 'Wyk. REGON', wykonawcaRegon);
    addIf('wykonawcaRodzaj', 'Rodzaj wyk.', wykonawcaRodzaj);
    addIf('wykonawcaImie', 'Imię wyk.', wykonawcaImie);
    addIf('wykonawcaNazwisko', 'Nazwisko wyk.', wykonawcaNazwisko);
    addIf('numerUmowy', 'Nr umowy', numerUmowy);
    return tags;
  }

  bool get isEmpty => activeTags.isEmpty;

  String get summaryLabel {
    final tags = activeTags;
    if (tags.isEmpty) return 'Wszystkie najnowsze umowy';
    return tags.take(3).map((t) => t.label).join(' • ') +
        (tags.length > 3 ? ' (+${tags.length - 3})' : '');
  }

  CruSearchCriteria withoutTag(String key) {
    return CruSearchCriteria(
      przedmiotUmowy: key == 'przedmiotUmowy' ? null : przedmiotUmowy,
      statusUmowy: key == 'statusUmowy' ? null : statusUmowy,
      regon: key == 'regon' ? null : regon,
      nip: key == 'nip' ? null : nip,
      nazwa: key == 'nazwa' ? null : nazwa,
      wartoscOd: key == 'wartoscOd' ? null : wartoscOd,
      wartoscDo: key == 'wartoscDo' ? null : wartoscDo,
      dataZawarciaOd: key == 'dataZawarciaOd' ? null : dataZawarciaOd,
      dataZawarciaDo: key == 'dataZawarciaDo' ? null : dataZawarciaDo,
      dataPublikacjiOd: key == 'dataPublikacjiOd' ? null : dataPublikacjiOd,
      dataPublikacjiDo: key == 'dataPublikacjiDo' ? null : dataPublikacjiDo,
      dataZmianyOd: key == 'dataZmianyOd' ? null : dataZmianyOd,
      dataZmianyDo: key == 'dataZmianyDo' ? null : dataZmianyDo,
      jsfpNazwa: key == 'jsfpNazwa' ? null : jsfpNazwa,
      jsfpRegon: key == 'jsfpRegon' ? null : jsfpRegon,
      jsfpNip: key == 'jsfpNip' ? null : jsfpNip,
      jsfpWojewodztwo: key == 'jsfpWojewodztwo' ? null : jsfpWojewodztwo,
      jsfpPowiat: key == 'jsfpPowiat' ? null : jsfpPowiat,
      jsfpGmina: key == 'jsfpGmina' ? null : jsfpGmina,
      jsfpMiejscowosc: key == 'jsfpMiejscowosc' ? null : jsfpMiejscowosc,
      jsfpKodPocztowy: key == 'jsfpKodPocztowy' ? null : jsfpKodPocztowy,
      wykonawcaNazwa: key == 'wykonawcaNazwa' ? null : wykonawcaNazwa,
      wykonawcaNip: key == 'wykonawcaNip' ? null : wykonawcaNip,
      wykonawcaRegon: key == 'wykonawcaRegon' ? null : wykonawcaRegon,
      wykonawcaRodzaj: key == 'wykonawcaRodzaj' ? null : wykonawcaRodzaj,
      wykonawcaImie: key == 'wykonawcaImie' ? null : wykonawcaImie,
      wykonawcaNazwisko: key == 'wykonawcaNazwisko' ? null : wykonawcaNazwisko,
      numerUmowy: key == 'numerUmowy' ? null : numerUmowy,
    );
  }

  CruSearchCriteria copyWith({
    String? przedmiotUmowy,
    bool clearPrzedmiot = false,
    String? statusUmowy,
    bool clearStatus = false,
    String? regon,
    String? nip,
    String? nazwa,
    String? wartoscOd,
    String? wartoscDo,
    String? dataZawarciaOd,
    String? dataZawarciaDo,
    String? dataPublikacjiOd,
    String? dataPublikacjiDo,
    String? dataZmianyOd,
    String? dataZmianyDo,
    String? jsfpNazwa,
    String? jsfpRegon,
    String? jsfpNip,
    String? jsfpWojewodztwo,
    String? jsfpPowiat,
    String? jsfpGmina,
    String? jsfpMiejscowosc,
    String? jsfpKodPocztowy,
    String? wykonawcaNazwa,
    String? wykonawcaNip,
    String? wykonawcaRegon,
    String? wykonawcaRodzaj,
    String? wykonawcaImie,
    String? wykonawcaNazwisko,
    String? numerUmowy,
  }) {
    return CruSearchCriteria(
      przedmiotUmowy:
          clearPrzedmiot ? null : (przedmiotUmowy ?? this.przedmiotUmowy),
      statusUmowy: clearStatus ? null : (statusUmowy ?? this.statusUmowy),
      regon: regon ?? this.regon,
      nip: nip ?? this.nip,
      nazwa: nazwa ?? this.nazwa,
      wartoscOd: wartoscOd ?? this.wartoscOd,
      wartoscDo: wartoscDo ?? this.wartoscDo,
      dataZawarciaOd: dataZawarciaOd ?? this.dataZawarciaOd,
      dataZawarciaDo: dataZawarciaDo ?? this.dataZawarciaDo,
      dataPublikacjiOd: dataPublikacjiOd ?? this.dataPublikacjiOd,
      dataPublikacjiDo: dataPublikacjiDo ?? this.dataPublikacjiDo,
      dataZmianyOd: dataZmianyOd ?? this.dataZmianyOd,
      dataZmianyDo: dataZmianyDo ?? this.dataZmianyDo,
      jsfpNazwa: jsfpNazwa ?? this.jsfpNazwa,
      jsfpRegon: jsfpRegon ?? this.jsfpRegon,
      jsfpNip: jsfpNip ?? this.jsfpNip,
      jsfpWojewodztwo: jsfpWojewodztwo ?? this.jsfpWojewodztwo,
      jsfpPowiat: jsfpPowiat ?? this.jsfpPowiat,
      jsfpGmina: jsfpGmina ?? this.jsfpGmina,
      jsfpMiejscowosc: jsfpMiejscowosc ?? this.jsfpMiejscowosc,
      jsfpKodPocztowy: jsfpKodPocztowy ?? this.jsfpKodPocztowy,
      wykonawcaNazwa: wykonawcaNazwa ?? this.wykonawcaNazwa,
      wykonawcaNip: wykonawcaNip ?? this.wykonawcaNip,
      wykonawcaRegon: wykonawcaRegon ?? this.wykonawcaRegon,
      wykonawcaRodzaj: wykonawcaRodzaj ?? this.wykonawcaRodzaj,
      wykonawcaImie: wykonawcaImie ?? this.wykonawcaImie,
      wykonawcaNazwisko: wykonawcaNazwisko ?? this.wykonawcaNazwisko,
      numerUmowy: numerUmowy ?? this.numerUmowy,
    );
  }

  Map<String, dynamic> toJson() => {
        'przedmiotUmowy': przedmiotUmowy,
        'statusUmowy': statusUmowy,
        'regon': regon,
        'nip': nip,
        'nazwa': nazwa,
        'wartoscOd': wartoscOd,
        'wartoscDo': wartoscDo,
        'dataZawarciaOd': dataZawarciaOd,
        'dataZawarciaDo': dataZawarciaDo,
        'dataPublikacjiOd': dataPublikacjiOd,
        'dataPublikacjiDo': dataPublikacjiDo,
        'dataZmianyOd': dataZmianyOd,
        'dataZmianyDo': dataZmianyDo,
        'jsfpNazwa': jsfpNazwa,
        'jsfpRegon': jsfpRegon,
        'jsfpNip': jsfpNip,
        'jsfpWojewodztwo': jsfpWojewodztwo,
        'jsfpPowiat': jsfpPowiat,
        'jsfpGmina': jsfpGmina,
        'jsfpMiejscowosc': jsfpMiejscowosc,
        'jsfpKodPocztowy': jsfpKodPocztowy,
        'wykonawcaNazwa': wykonawcaNazwa,
        'wykonawcaNip': wykonawcaNip,
        'wykonawcaRegon': wykonawcaRegon,
        'wykonawcaRodzaj': wykonawcaRodzaj,
        'wykonawcaImie': wykonawcaImie,
        'wykonawcaNazwisko': wykonawcaNazwisko,
        'numerUmowy': numerUmowy,
      };

  static CruSearchCriteria fromJson(Map<String, dynamic> json) {
    String? s(String k) => json[k]?.toString();
    return CruSearchCriteria(
      przedmiotUmowy: s('przedmiotUmowy'),
      statusUmowy: s('statusUmowy'),
      regon: s('regon'),
      nip: s('nip'),
      nazwa: s('nazwa'),
      wartoscOd: s('wartoscOd'),
      wartoscDo: s('wartoscDo'),
      dataZawarciaOd: s('dataZawarciaOd'),
      dataZawarciaDo: s('dataZawarciaDo'),
      dataPublikacjiOd: s('dataPublikacjiOd'),
      dataPublikacjiDo: s('dataPublikacjiDo'),
      dataZmianyOd: s('dataZmianyOd'),
      dataZmianyDo: s('dataZmianyDo'),
      jsfpNazwa: s('jsfpNazwa'),
      jsfpRegon: s('jsfpRegon'),
      jsfpNip: s('jsfpNip'),
      jsfpWojewodztwo: s('jsfpWojewodztwo'),
      jsfpPowiat: s('jsfpPowiat'),
      jsfpGmina: s('jsfpGmina'),
      jsfpMiejscowosc: s('jsfpMiejscowosc'),
      jsfpKodPocztowy: s('jsfpKodPocztowy'),
      wykonawcaNazwa: s('wykonawcaNazwa'),
      wykonawcaNip: s('wykonawcaNip'),
      wykonawcaRegon: s('wykonawcaRegon'),
      wykonawcaRodzaj: s('wykonawcaRodzaj'),
      wykonawcaImie: s('wykonawcaImie'),
      wykonawcaNazwisko: s('wykonawcaNazwisko'),
      numerUmowy: s('numerUmowy'),
    );
  }
}
