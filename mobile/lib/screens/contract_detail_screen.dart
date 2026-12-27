/// Ekran szczegółów pojedynczej umowy (leniwe pobieranie GET /agreement/{idUmowy}).
library;

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../api/cru_exceptions.dart';
import '../models/contract.dart';
import '../models/party.dart';
import '../state/app_state.dart';
import '../utils/formatters.dart';

class ContractDetailScreen extends StatefulWidget {
  const ContractDetailScreen({
    super.key,
    required this.appState,
    this.initialContract,
    this.contractId,
  }) : assert(initialContract != null || contractId != null);

  final CruAppState appState;
  final Contract? initialContract;
  final String? contractId;

  @override
  State<ContractDetailScreen> createState() => _ContractDetailScreenState();
}

class _ContractDetailScreenState extends State<ContractDetailScreen> {
  late Contract _contract;
  bool _loading = false;
  String? _error;

  String get _id => widget.initialContract?.idUmowy ?? widget.contractId!;

  @override
  void initState() {
    super.initState();
    _contract = widget.initialContract ?? Contract(idUmowy: _id);
    if (!_contract.loaded) {
      _loadDetails();
    }
  }

  Future<void> _loadDetails({bool refresh = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final fetched = await widget.appState.apiClient.getAgreement(_id);
      if (!mounted) return;
      setState(() {
        _contract = fetched;
        _loading = false;
      });
    } on CruException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Nie udało się pobrać szczegółów umowy: $e';
        _loading = false;
      });
    }
  }

  void _copy(String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Skopiowano $label: $value'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final isFav = widget.appState.isFavorite(_id);
        return Scaffold(
          appBar: AppBar(
            title: const Text('Szczegóły umowy'),
            actions: [
              IconButton(
                icon: Icon(
                  isFav
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                ),
                tooltip: isFav ? 'Usuń z zapisanych' : 'Zapisz umowę',
                onPressed: () => widget.appState.toggleFavorite(_contract),
              ),
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: 'Odśwież z API',
                onPressed: _loading ? null : () => _loadDetails(refresh: true),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () => _loadDetails(refresh: true),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: LinearProgressIndicator(),
                  ),
                if (_error != null)
                  Card(
                    color: colors.errorContainer,
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline,
                              color: colors.onErrorContainer),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _error!,
                              style: TextStyle(color: colors.onErrorContainer),
                            ),
                          ),
                          TextButton(
                            onPressed: () => _loadDetails(refresh: true),
                            child: const Text('Ponów'),
                          ),
                        ],
                      ),
                    ),
                  ),
                _buildHeaderCard(theme, colors),
                const SizedBox(height: 12),
                _buildBasicInfoCard(theme, colors),
                const SizedBox(height: 12),
                if (_contract.loaded) ...[
                  _buildPartiesSection(theme, colors),
                  if (_contract.zmianyUmowy.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildChangesSection(theme, colors),
                  ],
                  const SizedBox(height: 12),
                  _buildRawJsonSection(theme, colors),
                ] else if (!_loading && _error == null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Szczegóły stron umowy nie zostały jeszcze pobrane.',
                            ),
                          ),
                          FilledButton(
                            onPressed: () => _loadDetails(refresh: true),
                            child: const Text('Pobierz'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeaderCard(ThemeData theme, ColorScheme colors) {
    final active = _contract.isActive;
    final statusLabel = _contract.statusUmowy ?? 'Nieznany status';
    final contractNumber = _contract.brakNumeruUmowy == true
        ? 'Brak numeru umowy'
        : (_contract.numerUmowy ?? '—');

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: active
                        ? const Color(0xFFE6F4EA)
                        : colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    statusLabel,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: active
                          ? const Color(0xFF137333)
                          : colors.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Spacer(),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _copy('ID umowy', _contract.idUmowy),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.copy_rounded,
                            size: 14, color: colors.onSurfaceVariant),
                        const SizedBox(width: 4),
                        Text(
                          'UUID',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              formatPln(_contract.effectiveAmount),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: colors.primary,
              ),
            ),
            if (_contract.opisWartosciPrzedmiotu != null) ...[
              const SizedBox(height: 4),
              Text(
                _contract.opisWartosciPrzedmiotu!,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
            if (_contract.niejawnoscWartosciPrzedmiotu != null) ...[
              const SizedBox(height: 4),
              Text(
                'Niejawność wartości: ${_contract.niejawnoscWartosciPrzedmiotu}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.error,
                ),
              ),
            ],
            const Divider(height: 24),
            Text(
              'Przedmiot umowy',
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            SelectableText(
              _contract.przedmiotUmowy ?? '(brak opisu przedmiotu)',
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
            if (_contract.niejawnoscPrzedmiotu != null) ...[
              const SizedBox(height: 6),
              Text(
                'Niejawność przedmiotu: ${_contract.niejawnoscPrzedmiotu}',
                style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
              ),
            ],
            if (_contract.loaded) ...[
              const SizedBox(height: 12),
              _InfoRow(
                label: 'Numer umowy',
                value: contractNumber,
                onCopy: _contract.numerUmowy != null
                    ? () => _copy('numer umowy', _contract.numerUmowy!)
                    : null,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBasicInfoCard(ThemeData theme, ColorScheme colors) {
    final okres = _contract.umowaNaCzasNieoznaczony == true
        ? 'Czas nieoznaczony'
        : (_contract.okresObowiazywania ?? '—');
    final finansowanie = _contract.finansowanaZeSrodkowPublicznych == null
        ? '—'
        : (_contract.finansowanaZeSrodkowPublicznych! ? 'Tak' : 'Nie');

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Daty i parametry',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            _InfoRow(
              label: 'Data zawarcia',
              value: formatDatePl(_contract.dataZawarciaUmowy),
            ),
            _InfoRow(
              label: 'Data zakończenia',
              value: formatDatePl(_contract.dataZakonczeniaUmowy),
            ),
            if (_contract.loaded) ...[
              _InfoRow(label: 'Okres obowiązywania', value: okres),
              _InfoRow(
                label: 'Środki publiczne',
                value: finansowanie,
              ),
              _InfoRow(
                label: 'Data publikacji',
                value: formatDatePl(_contract.dataPublikacji),
              ),
              if (_contract.dataPublikacjiOstatniejZmiany != null)
                _InfoRow(
                  label: 'Ostatnia zmiana',
                  value: formatDatePl(_contract.dataPublikacjiOstatniejZmiany),
                ),
            ],
            _InfoRow(
              label: 'ID umowy',
              value: _contract.idUmowy,
              onCopy: () => _copy('ID umowy', _contract.idUmowy),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPartiesSection(ThemeData theme, ColorScheme colors) {
    final jednostki = _contract.jednostki;
    final kontrahenci = _contract.kontrahenci;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (jednostki.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Text(
              'Jednostka JSFP (zamawiający)',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ...jednostki.map((p) => _PartyCard(party: p, onCopy: _copy)),
          const SizedBox(height: 8),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: Text(
            'Kontrahenci / inne strony (${kontrahenci.length})',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (kontrahenci.isEmpty)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: colors.outlineVariant),
            ),
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Brak danych o kontrahentach w odpowiedzi API.'),
            ),
          )
        else
          ...kontrahenci.map((p) => _PartyCard(party: p, onCopy: _copy)),
      ],
    );
  }

  Widget _buildChangesSection(ThemeData theme, ColorScheme colors) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Zmiany umowy (${_contract.zmianyUmowy.length})',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            ..._contract.zmianyUmowy.asMap().entries.map((entry) {
              final idx = entry.key + 1;
              final item = entry.value;
              return Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Zmiana #$idx',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ...item.entries
                        .where((e) => e.value != null)
                        .map((e) => _InfoRow(
                              label: e.key,
                              value: e.value.toString(),
                            )),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildRawJsonSection(ThemeData theme, ColorScheme colors) {
    final formattedJson =
        const JsonEncoder.withIndent('  ').convert(_contract.raw);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        title: const Text(
          'Surowa odpowiedź JSON',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.copy_all_rounded, size: 20),
          tooltip: 'Kopiuj JSON',
          onPressed: () => _copy('JSON umowy', formattedJson),
        ),
        children: [
          Container(
            width: double.infinity,
            color: colors.surfaceContainerLowest,
            padding: const EdgeInsets.all(12),
            child: SelectableText(
              formattedJson,
              style: theme.textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
                fontSize: 11.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PartyCard extends StatelessWidget {
  const _PartyCard({required this.party, required this.onCopy});

  final Party party;
  final void Function(String label, String value) onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final address = party.adres;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  party.isJsfp
                      ? Icons.account_balance_outlined
                      : Icons.business_outlined,
                  size: 18,
                  color: colors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    party.displayName,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (party.rodzaj != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: colors.secondaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      party.rodzaj!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSecondaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (party.nip != null)
              _InfoRow(
                label: 'NIP',
                value: party.nip!,
                onCopy: () => onCopy('NIP', party.nip!),
              ),
            if (party.regon != null)
              _InfoRow(
                label: 'REGON',
                value: party.regon!,
                onCopy: () => onCopy('REGON', party.regon!),
              ),
            if (party.kraj != null)
              _InfoRow(label: 'Kraj', value: party.kraj!),
            if (party.czyKonsorcjum == true)
              const _InfoRow(label: 'Konsorcjum', value: 'Tak'),
            if (party.niejawnoscStrony != null)
              _InfoRow(
                label: 'Niejawność strony',
                value: party.niejawnoscStrony!,
              ),
            if (address != null && address.formattedLine.isNotEmpty)
              _InfoRow(
                label: 'Adres',
                value: address.formattedLine,
              ),
            if (address != null && address.regionLine != null)
              _InfoRow(
                label: 'Lokalizacja',
                value: address.regionLine!,
              ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.onCopy,
  });

  final String label;
  final String value;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (onCopy != null)
            InkWell(
              onTap: onCopy,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Icon(
                  Icons.copy_rounded,
                  size: 15,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
