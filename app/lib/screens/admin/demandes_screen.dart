import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import '../../core/theme.dart';
import 'demande_detail_screen.dart';

const _statuts = ['Reçue', 'Proposée', 'Acceptée', 'Refusée', 'Rejetée'];
const frequences = ['Ponctuel', 'Hebdomadaire', 'Aux deux semaines', 'Mensuel', 'Autre'];

class DemandesScreen extends StatefulWidget {
  const DemandesScreen({super.key});
  @override
  State<DemandesScreen> createState() => _DemandesScreenState();
}

class _DemandesScreenState extends State<DemandesScreen> {
  String? _statut;
  String _q = '';
  final _search = TextEditingController();
  int _version = 0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<List<DemandeItem>> _load(ApiClient api) async {
    final query = <String, String>{if (_statut != null) 'statut': _statut!, if (_q.isNotEmpty) 'q': _q};
    final r = await api.get('/demandes', query: query) as List;
    return r.cast<Json>().map(DemandeItem.fromJson).toList();
  }

  Future<void> _create(BuildContext context) async {
    final created = await showFormDialog<bool>(context, title: 'Nouvelle demande', builder: (_) => const _NewDemandeForm());
    if (created == true) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    final api = context.read<ApiClient>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context),
        icon: const Icon(Icons.add),
        label: const Text('Nouvelle demande'),
      ),
      body: PageBody(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: deco(context, 'Rechercher (référence ou client)', icon: Icons.search).copyWith(
                suffixIcon: _q.isEmpty ? null : IconButton(icon: const Icon(Icons.clear), onPressed: () { _search.clear(); setState(() { _q = ''; _version++; }); }),
              ),
              onSubmitted: (v) => setState(() { _q = v.trim(); _version++; }),
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
              Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: const Text('Toutes'), selected: _statut == null, onSelected: (_) => setState(() { _statut = null; _version++; }))),
              for (final s in _statuts)
                Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(s), selected: _statut == s, onSelected: (_) => setState(() { _statut = s; _version++; }))),
            ]),
          ),
          Expanded(
            child: AsyncView<List<DemandeItem>>(
              key: ValueKey('$_statut|$_q|$_version'),
              load: () => _load(api),
              builder: (context, list, reload) {
                if (list.isEmpty) return const EmptyState(icon: Icons.inbox_outlined, title: 'Aucune demande', subtitle: 'Aucune demande ne correspond à ces critères.');
                return RefreshIndicator(
                  onRefresh: reload,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) => _DemandeTile(d: list[i], onTap: () async {
                      await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => DemandeDetailScreen(refDem: list[i].ref)));
                      await reload();
                    }),
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

class _DemandeTile extends StatelessWidget {
  const _DemandeTile({required this.d, required this.onTap});
  final DemandeItem d;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Panel(
      accent: d.couleur ?? cs.outlineVariant,
      onTap: onTap,
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(d.ref, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(width: 8),
              Text(fmtDateMedium(d.date), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
            ]),
            const SizedBox(height: 2),
            Text(d.clientComplet, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text([d.frequence, if (d.collection != null) d.collection!, if (d.montantFinal != null) fmtMoney(d.montantFinal!)].join(' · '),
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
          ]),
        ),
        StatusChip(d.statut),
      ]),
    );
  }
}

class _NewDemandeForm extends StatefulWidget {
  const _NewDemandeForm();
  @override
  State<_NewDemandeForm> createState() => _NewDemandeFormState();
}

class _NewDemandeFormState extends State<_NewDemandeForm> {
  final _key = GlobalKey<FormState>();
  final _desc = TextEditingController();
  String? _clientId;
  String _freq = frequences.first;
  bool _busy = false;
  late final Future<List<ClientItem>> _clients;

  @override
  void initState() {
    super.initState();
    _clients = context.read<ApiClient>().get('/clients', query: {'statut': 'Actif'}).then((r) => (r as List).cast<Json>().map(ClientItem.fromJson).toList());
  }

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    try {
      await context.read<ApiClient>().post('/demandes', {'idCli': _clientId, 'frequence': _freq, 'description': _desc.text.trim()});
      nav.pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<ClientItem>>(
        future: _clients,
        builder: (context, snap) {
          if (snap.hasError) return ErrorState(error: snap.error!);
          if (!snap.hasData) return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
          return Form(
            key: _key,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                DropdownButtonFormField<String>(
                  initialValue: _clientId,
                  isExpanded: true,
                  decoration: deco(context, 'Client', icon: Icons.person_outline),
                  items: [for (final c in snap.data!) DropdownMenuItem(value: c.id, child: Text('${c.nomComplet} — ${c.adresse}', overflow: TextOverflow.ellipsis))],
                  onChanged: (v) => setState(() => _clientId = v),
                  validator: (v) => v == null ? 'Choisissez un client.' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _freq,
                  decoration: deco(context, 'Fréquence souhaitée', icon: Icons.repeat),
                  items: [for (final f in frequences) DropdownMenuItem(value: f, child: Text(f))],
                  onChanged: (v) => setState(() => _freq = v ?? _freq),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _desc,
                  maxLines: 4,
                  maxLength: 500,
                  decoration: deco(context, 'Besoin du client (type de service, lieu, attentes)'),
                  validator: (v) => (v == null || v.trim().length < 5) ? 'Décrivez brièvement le besoin.' : null,
                ),
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Annuler')),
                  const SizedBox(width: 8),
                  FilledButton(onPressed: _busy ? null : _save, child: const Text('Enregistrer')),
                ]),
              ]),
            ),
          );
        },
      );
}
