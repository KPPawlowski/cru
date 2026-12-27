/// Arkusz zaawansowanych filtrów wyszukiwania w API CRU.
library;

import 'package:material_ui/material_ui.dart';

import '../models/search_criteria.dart';
import '../utils/formatters.dart';

class FilterBottomSheet extends StatefulWidget {
  const FilterBottomSheet({
    super.key,
    required this.initialCriteria,
  });

  final CruSearchCriteria initialCriteria;

  static Future<CruSearchCriteria?> show(
    BuildContext context,
    CruSearchCriteria current,
  ) {
    return showModalBottomSheet<CruSearchCriteria>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => FilterBottomSheet(initialCriteria: current),
    );
  }

  @override
  State<FilterBottomSheet> createState() => _FilterBottomSheetState();
}

class _FilterBottomSheetState extends State<FilterBottomSheet> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _przedmiotCtrl;
  late final TextEditingController _regonCtrl;
  late final TextEditingController _nipCtrl;
  late final TextEditingController _nazwaCtrl;
  late final TextEditingController _wartoscOdCtrl;
  late final TextEditingController _wartoscDoCtrl;
  late final TextEditingController _dataZawarciaOdCtrl;
  late final TextEditingController _dataZawarciaDoCtrl;
  late final TextEditingController _dataPublikacjiOdCtrl;
  late final TextEditingController _dataPublikacjiDoCtrl;

  late final TextEditingController _jsfpNazwaCtrl;
  late final TextEditingController _jsfpRegonCtrl;
  late final TextEditingController _jsfpNipCtrl;
  late final TextEditingController _jsfpPowiatCtrl;
  late final TextEditingController _jsfpGminaCtrl;
  late final TextEditingController _jsfpMiejscowoscCtrl;
  late final TextEditingController _jsfpKodCtrl;

  late final TextEditingController _wykNazwaCtrl;
  late final TextEditingController _wykNipCtrl;
  late final TextEditingController _wykRegonCtrl;
  late final TextEditingController _wykImieCtrl;
  late final TextEditingController _wykNazwiskoCtrl;

  late final TextEditingController _numerUmowyCtrl;

  String? _statusUmowy;
  String? _jsfpWojewodztwo;
  String? _wykRodzaj;

  @override
  void initState() {
    super.initState();
    final c = widget.initialCriteria;
    _przedmiotCtrl = TextEditingController(text: c.przedmiotUmowy ?? '');
    _regonCtrl = TextEditingController(text: c.regon ?? '');
    _nipCtrl = TextEditingController(text: c.nip ?? '');
    _nazwaCtrl = TextEditingController(text: c.nazwa ?? '');
    _wartoscOdCtrl = TextEditingController(text: c.wartoscOd ?? '');
    _wartoscDoCtrl = TextEditingController(text: c.wartoscDo ?? '');
    _dataZawarciaOdCtrl = TextEditingController(text: c.dataZawarciaOd ?? '');
    _dataZawarciaDoCtrl = TextEditingController(text: c.dataZawarciaDo ?? '');
    _dataPublikacjiOdCtrl =
        TextEditingController(text: c.dataPublikacjiOd ?? '');
    _dataPublikacjiDoCtrl =
        TextEditingController(text: c.dataPublikacjiDo ?? '');

    _jsfpNazwaCtrl = TextEditingController(text: c.jsfpNazwa ?? '');
    _jsfpRegonCtrl = TextEditingController(text: c.jsfpRegon ?? '');
    _jsfpNipCtrl = TextEditingController(text: c.jsfpNip ?? '');
    _jsfpPowiatCtrl = TextEditingController(text: c.jsfpPowiat ?? '');
    _jsfpGminaCtrl = TextEditingController(text: c.jsfpGmina ?? '');
    _jsfpMiejscowoscCtrl = TextEditingController(text: c.jsfpMiejscowosc ?? '');
    _jsfpKodCtrl = TextEditingController(text: c.jsfpKodPocztowy ?? '');

    _wykNazwaCtrl = TextEditingController(text: c.wykonawcaNazwa ?? '');
    _wykNipCtrl = TextEditingController(text: c.wykonawcaNip ?? '');
    _wykRegonCtrl = TextEditingController(text: c.wykonawcaRegon ?? '');
    _wykImieCtrl = TextEditingController(text: c.wykonawcaImie ?? '');
    _wykNazwiskoCtrl = TextEditingController(text: c.wykonawcaNazwisko ?? '');

    _numerUmowyCtrl = TextEditingController(text: c.numerUmowy ?? '');

    _statusUmowy = c.statusUmowy;
    _jsfpWojewodztwo = c.jsfpWojewodztwo;
    _wykRodzaj = c.wykonawcaRodzaj;
  }

  @override
  void dispose() {
    for (final ctrl in [
      _przedmiotCtrl,
      _regonCtrl,
      _nipCtrl,
      _nazwaCtrl,
      _wartoscOdCtrl,
      _wartoscDoCtrl,
      _dataZawarciaOdCtrl,
      _dataZawarciaDoCtrl,
      _dataPublikacjiOdCtrl,
      _dataPublikacjiDoCtrl,
      _jsfpNazwaCtrl,
      _jsfpRegonCtrl,
      _jsfpNipCtrl,
      _jsfpPowiatCtrl,
      _jsfpGminaCtrl,
      _jsfpMiejscowoscCtrl,
      _jsfpKodCtrl,
      _wykNazwaCtrl,
      _wykNipCtrl,
      _wykRegonCtrl,
      _wykImieCtrl,
      _wykNazwiskoCtrl,
      _numerUmowyCtrl,
    ]) {
      ctrl.dispose();
    }
    super.dispose();
  }

  void _clearAll() {
    setState(() {
      for (final ctrl in [
        _przedmiotCtrl,
        _regonCtrl,
        _nipCtrl,
        _nazwaCtrl,
        _wartoscOdCtrl,
        _wartoscDoCtrl,
        _dataZawarciaOdCtrl,
        _dataZawarciaDoCtrl,
        _dataPublikacjiOdCtrl,
        _dataPublikacjiDoCtrl,
        _jsfpNazwaCtrl,
        _jsfpRegonCtrl,
        _jsfpNipCtrl,
        _jsfpPowiatCtrl,
        _jsfpGminaCtrl,
        _jsfpMiejscowoscCtrl,
        _jsfpKodCtrl,
        _wykNazwaCtrl,
        _wykNipCtrl,
        _wykRegonCtrl,
        _wykImieCtrl,
        _wykNazwiskoCtrl,
        _numerUmowyCtrl,
      ]) {
        ctrl.clear();
      }
      _statusUmowy = null;
      _jsfpWojewodztwo = null;
      _wykRodzaj = null;
    });
  }

  Future<void> _pickDate(TextEditingController controller) async {
    final initial = DateTime.tryParse(controller.text.trim()) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      controller.text = formatDateIso(picked);
    }
  }

  String? _validateDate(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    try {
      CruSearchCriteria.normalizeDate(value);
      return null;
    } on FormatException catch (e) {
      return e.message;
    }
  }

  String? _validateAmount(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    try {
      CruSearchCriteria.normalizeNumber(value);
      return null;
    } on FormatException catch (e) {
      return e.message;
    }
  }

  void _apply() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final criteria = CruSearchCriteria(
      przedmiotUmowy: CruSearchCriteria.normalizeText(_przedmiotCtrl.text),
      statusUmowy: _statusUmowy,
      regon: CruSearchCriteria.normalizeText(_regonCtrl.text),
      nip: CruSearchCriteria.normalizeText(_nipCtrl.text),
      nazwa: CruSearchCriteria.normalizeText(_nazwaCtrl.text),
      wartoscOd: CruSearchCriteria.normalizeText(_wartoscOdCtrl.text),
      wartoscDo: CruSearchCriteria.normalizeText(_wartoscDoCtrl.text),
      dataZawarciaOd:
          CruSearchCriteria.normalizeDate(_dataZawarciaOdCtrl.text),
      dataZawarciaDo:
          CruSearchCriteria.normalizeDate(_dataZawarciaDoCtrl.text),
      dataPublikacjiOd:
          CruSearchCriteria.normalizeDate(_dataPublikacjiOdCtrl.text),
      dataPublikacjiDo:
          CruSearchCriteria.normalizeDate(_dataPublikacjiDoCtrl.text),
      jsfpNazwa: CruSearchCriteria.normalizeText(_jsfpNazwaCtrl.text),
      jsfpRegon: CruSearchCriteria.normalizeText(_jsfpRegonCtrl.text),
      jsfpNip: CruSearchCriteria.normalizeText(_jsfpNipCtrl.text),
      jsfpWojewodztwo: _jsfpWojewodztwo,
      jsfpPowiat: CruSearchCriteria.normalizeText(_jsfpPowiatCtrl.text),
      jsfpGmina: CruSearchCriteria.normalizeText(_jsfpGminaCtrl.text),
      jsfpMiejscowosc:
          CruSearchCriteria.normalizeText(_jsfpMiejscowoscCtrl.text),
      jsfpKodPocztowy: CruSearchCriteria.normalizeText(_jsfpKodCtrl.text),
      wykonawcaNazwa: CruSearchCriteria.normalizeText(_wykNazwaCtrl.text),
      wykonawcaNip: CruSearchCriteria.normalizeText(_wykNipCtrl.text),
      wykonawcaRegon: CruSearchCriteria.normalizeText(_wykRegonCtrl.text),
      wykonawcaRodzaj: _wykRodzaj,
      wykonawcaImie: CruSearchCriteria.normalizeText(_wykImieCtrl.text),
      wykonawcaNazwisko: CruSearchCriteria.normalizeText(_wykNazwiskoCtrl.text),
      numerUmowy: CruSearchCriteria.normalizeText(_numerUmowyCtrl.text),
    );
    Navigator.of(context).pop(criteria);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Filtry wyszukiwania',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _clearAll,
                    child: const Text('Wyczyść wszystko'),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  children: [
                    _SectionHeader(
                      title: 'Ogólne i przedmiot umowy',
                      subtitle: 'Sekcja menuGlowne — dopasowuje dowolną stronę',
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _przedmiotCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Przedmiot umowy (fragment tekstu)',
                        hintText: 'np. materiały, usługi IT, dostawa',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      initialValue: _statusUmowy,
                      decoration: const InputDecoration(
                        labelText: 'Status umowy',
                      ),
                      items: const [
                        DropdownMenuItem(value: null, child: Text('Wszystkie')),
                        DropdownMenuItem(
                            value: 'Aktywna', child: Text('Aktywna')),
                        DropdownMenuItem(
                            value: 'Nieaktywna', child: Text('Nieaktywna')),
                      ],
                      onChanged: (v) => setState(() => _statusUmowy = v),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _wartoscOdCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            validator: _validateAmount,
                            decoration: const InputDecoration(
                              labelText: 'Wartość od (PLN)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _wartoscDoCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            validator: _validateAmount,
                            decoration: const InputDecoration(
                              labelText: 'Wartość do (PLN)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _DateField(
                            controller: _dataZawarciaOdCtrl,
                            label: 'Zawarta od',
                            validator: _validateDate,
                            onPick: () => _pickDate(_dataZawarciaOdCtrl),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _DateField(
                            controller: _dataZawarciaDoCtrl,
                            label: 'Zawarta do',
                            validator: _validateDate,
                            onPick: () => _pickDate(_dataZawarciaDoCtrl),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _DateField(
                            controller: _dataPublikacjiOdCtrl,
                            label: 'Publikacja od',
                            validator: _validateDate,
                            onPick: () => _pickDate(_dataPublikacjiOdCtrl),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _DateField(
                            controller: _dataPublikacjiDoCtrl,
                            label: 'Publikacja do',
                            validator: _validateDate,
                            onPick: () => _pickDate(_dataPublikacjiDoCtrl),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _nazwaCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nazwa dowolnej strony umowy',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _regonCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'REGON (dowolna strona)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _nipCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'NIP (dowolna strona)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _numerUmowyCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Numer umowy (sekcja daneUmowy)',
                        hintText: 'np. UZ/306/219/11/2026',
                      ),
                    ),
                    const SizedBox(height: 20),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      initiallyExpanded: _hasJsfpFilters(),
                      title: const Text(
                        'Jednostka JSFP (zamawiający)',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text('Sekcja jsfp — tylko zamawiający'),
                      children: [
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _jsfpNazwaCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Nazwa jednostki JSFP',
                            hintText: 'np. UNIWERSYTET ŁÓDZKI',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _jsfpRegonCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'REGON JSFP',
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _jsfpNipCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'NIP JSFP',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String?>(
                          initialValue: CruSearchCriteria.wojewodztwa
                                  .contains(_jsfpWojewodztwo)
                              ? _jsfpWojewodztwo
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Województwo JSFP',
                          ),
                          items: [
                            const DropdownMenuItem(
                                value: null, child: Text('Dowolne')),
                            ...CruSearchCriteria.wojewodztwa.map(
                              (w) => DropdownMenuItem(value: w, child: Text(w)),
                            ),
                          ],
                          onChanged: (v) =>
                              setState(() => _jsfpWojewodztwo = v),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _jsfpPowiatCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Powiat',
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _jsfpGminaCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Gmina',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _jsfpMiejscowoscCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Miejscowość',
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _jsfpKodCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Kod pocztowy',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      initiallyExpanded: _hasWykonawcaFilters(),
                      title: const Text(
                        'Kontrahent / Wykonawca',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                          'Sekcja inneStronyUmowy — tylko kontrahent'),
                      children: [
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _wykNazwaCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Nazwa kontrahenta',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _wykNipCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'NIP kontrahenta',
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _wykRegonCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'REGON kontrahenta',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String?>(
                          initialValue: _wykRodzaj,
                          decoration: const InputDecoration(
                            labelText: 'Rodzaj kontrahenta',
                          ),
                          items: const [
                            DropdownMenuItem(
                                value: null, child: Text('Dowolny')),
                            DropdownMenuItem(
                                value: 'Przedsiębiorca',
                                child: Text('Przedsiębiorca')),
                            DropdownMenuItem(
                                value: 'Osoba fizyczna',
                                child: Text('Osoba fizyczna')),
                          ],
                          onChanged: (v) => setState(() => _wykRodzaj = v),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _wykImieCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Imię (osoba fizyczna)',
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _wykNazwiskoCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Nazwisko (osoba fizyczna)',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _apply,
                  icon: const Icon(Icons.search),
                  label: const Text('Zastosuj filtry i wyszukaj'),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  bool _hasJsfpFilters() =>
      _jsfpNazwaCtrl.text.isNotEmpty ||
      _jsfpRegonCtrl.text.isNotEmpty ||
      _jsfpNipCtrl.text.isNotEmpty ||
      _jsfpWojewodztwo != null ||
      _jsfpPowiatCtrl.text.isNotEmpty ||
      _jsfpGminaCtrl.text.isNotEmpty ||
      _jsfpMiejscowoscCtrl.text.isNotEmpty ||
      _jsfpKodCtrl.text.isNotEmpty;

  bool _hasWykonawcaFilters() =>
      _wykNazwaCtrl.text.isNotEmpty ||
      _wykNipCtrl.text.isNotEmpty ||
      _wykRegonCtrl.text.isNotEmpty ||
      _wykRodzaj != null ||
      _wykImieCtrl.text.isNotEmpty ||
      _wykNazwiskoCtrl.text.isNotEmpty;
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          subtitle,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.controller,
    required this.label,
    required this.validator,
    required this.onPick,
  });

  final TextEditingController controller;
  final String label;
  final FormFieldValidator<String> validator;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: 'RRRR-MM-DD',
        suffixIcon: IconButton(
          icon: const Icon(Icons.calendar_today_outlined, size: 18),
          tooltip: 'Wybierz datę',
          onPressed: onPick,
        ),
      ),
    );
  }
}
