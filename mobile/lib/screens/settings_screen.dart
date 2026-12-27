/// Ekran ustawień API CRU, wyszukiwania po ID umowy oraz informacji o rejestrze.
library;

import 'package:material_ui/material_ui.dart';

import '../api/cru_client.dart';
import '../state/app_state.dart';
import 'contract_detail_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.appState});

  final CruAppState appState;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _baseUrlCtrl;
  late final TextEditingController _userAgentCtrl;
  final TextEditingController _uuidCtrl = TextEditingController();

  late int _pageSize;
  late int _intervalMs;

  @override
  void initState() {
    super.initState();
    _baseUrlCtrl = TextEditingController(text: widget.appState.baseUrl);
    _userAgentCtrl = TextEditingController(text: widget.appState.userAgent);
    _pageSize = widget.appState.pageSize;
    _intervalMs = widget.appState.minRequestIntervalMs;
  }

  @override
  void dispose() {
    _baseUrlCtrl.dispose();
    _userAgentCtrl.dispose();
    _uuidCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveSettings() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await widget.appState.updateSettings(
      baseUrl: _baseUrlCtrl.text,
      pageSize: _pageSize,
      minRequestIntervalMs: _intervalMs,
      userAgent: _userAgentCtrl.text,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Zapisano ustawienia klienta API CRU')),
    );
  }

  Future<void> _resetSettings() async {
    await widget.appState.resetSettings();
    if (!mounted) return;
    setState(() {
      _baseUrlCtrl.text = widget.appState.baseUrl;
      _userAgentCtrl.text = widget.appState.userAgent;
      _pageSize = widget.appState.pageSize;
      _intervalMs = widget.appState.minRequestIntervalMs;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Przywrócono ustawienia domyślne')),
    );
  }

  void _openByUuid() {
    final id = _uuidCtrl.text.trim();
    if (id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Podaj identyfikator UUID umowy')),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ContractDetailScreen(
          appState: widget.appState,
          contractId: id,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ustawienia i narzędzia'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Card(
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
                    'Otwórz umowę po identyfikatorze',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Bezpośrednie wywołanie GET /agreement/{idUmowy}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _uuidCtrl,
                          decoration: const InputDecoration(
                            labelText: 'ID umowy (UUID)',
                            hintText: 'np. 0011f69c-04c5-4d58-94a3-b6977bbfab1f',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _openByUuid,
                        child: const Text('Otwórz'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: colors.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Konfiguracja połączenia API',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _resetSettings,
                          child: const Text('Domyślne'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _baseUrlCtrl,
                      keyboardType: TextInputType.url,
                      validator: (value) {
                        final text = (value ?? '').trim();
                        if (text.isEmpty) return 'Podaj adres bazowy API';
                        final uri = Uri.tryParse(text);
                        if (uri == null ||
                            !(uri.isScheme('https') || uri.isScheme('http')) ||
                            uri.host.isEmpty) {
                          return 'Podaj poprawny URL http:// lub https://';
                        }
                        return null;
                      },
                      decoration: const InputDecoration(
                        labelText: 'Adres bazowy API (baseUrl)',
                        helperText:
                            'Domyślnie: ${CruApiClient.defaultBaseUrl}',
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _userAgentCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nagłówek User-Agent',
                        helperText:
                            'Identyfikacja aplikacji wobec serwera rejestrumow.gov.pl',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Liczba umów na stronę: $_pageSize (maks. 50)',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Slider(
                      value: _pageSize.toDouble(),
                      min: 5,
                      max: 50,
                      divisions: 9,
                      label: '$_pageSize',
                      onChanged: (v) => setState(() => _pageSize = v.round()),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Minimalny odstęp między żądaniami: $_intervalMs ms',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Chroni przed limitem żądań serwisu (zalecane min. 500 ms).',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    Slider(
                      value: _intervalMs.toDouble(),
                      min: 0,
                      max: 2000,
                      divisions: 20,
                      label: '$_intervalMs ms',
                      onChanged: (v) => setState(() => _intervalMs = v.round()),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _saveSettings,
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('Zapisz ustawienia'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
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
                    'O rejestrze i zgodności',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '• Źródło danych: publiczny endpoint tylko-do-odczytu serwisu rejestrumow.gov.pl (/api-dp/v1).\n'
                    '• Podstawa prawna jawności: art. 34 ustawy z dnia 27 sierpnia 2009 r. o finansach publicznych.\n'
                    '• Leniwe ładowanie szczegółów: pełne dane stron umowy pobierane są dopiero po otwarciu wybranej umowy.\n'
                    '• Uwaga dot. RODO: niektóre umowy zawierają dane osób fizycznych — przetwarzaj je zgodnie z przepisami.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
