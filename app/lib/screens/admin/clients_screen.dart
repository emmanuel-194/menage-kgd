import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import 'demande_detail_screen.dart';

class ClientsScreen extends StatefulWidget {
  const ClientsScreen({super.key});
  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  final _search = TextEditingController();
  String _q = '';
  int _version = 0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _add(BuildContext context) async {
    final ok = await showFormDialog<bool>(context, title: 'Nouveau client', builder: (_) => const ClientForm());
    if (ok == true) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    final api = context.read<ApiClient>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _add(context), icon: const Icon(Icons.person_add_alt), label: const Text('Nouveau client')),
      body: PageBody(
        maxWidth: 900,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: deco(context, 'Rechercher (nom, téléphone, courriel)', icon: Icons.search).copyWith(
                suffixIcon: _q.isEmpty ? null : IconButton(icon: const Icon(Icons.clear), onPressed: () { _search.clear(); setState(() { _q = ''; _version++; }); }),
              ),
              onSubmitted: (v) => setState(() { _q = v.trim(); _version++; }),
            ),
          ),
          Expanded(
            child: AsyncView<List<ClientItem>>(
              key: ValueKey('$_q|$_version'),
              load: () async => (await api.get('/clients', query: {if (_q.isNotEmpty) 'q': _q}) as List).cast<Json>().map(ClientItem.fromJson).toList(),
              builder: (context, list, reload) {
                if (list.isEmpty) return const EmptyState(icon: Icons.people_outline, title: 'Aucun client');
                return RefreshIndicator(
                  onRefresh: reload,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final c = list[i];
                      return Panel(
                        onTap: () async {
                          await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => ClientDetailScreen(id: c.id)));
                          await reload();
                        },
                        child: Row(children: [
                          Avatar(initials(c.prenom, c.nom)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(c.nomComplet, style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text('${c.telephone} · ${c.adresse}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                            ]),
                          ),
                          if (c.type == 'Commercial') const Padding(padding: EdgeInsets.only(right: 8), child: Chip(label: Text('Commercial'), visualDensity: VisualDensity.compact)),
                          if (c.statut != 'Actif') StatusChip(c.statut),
                        ]),
                      );
                    },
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

class ClientDetailScreen extends StatelessWidget {
  const ClientDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final api = context.read<ApiClient>();
    return AsyncView<ClientItem>(
      load: () async => ClientItem.fromJson(await api.get('/clients/$id') as Json),
      builder: (context, c, reload) {
        final cs = Theme.of(context).colorScheme;
        return Scaffold(
          appBar: AppBar(
            title: Text(c.nomComplet),
            actions: [
              IconButton(
                tooltip: 'Modifier',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () async {
                  final ok = await showFormDialog<bool>(context, title: 'Modifier le client', builder: (_) => ClientForm(existing: c));
                  if (ok == true) await reload();
                },
              ),
            ],
          ),
          body: PageBody(
            maxWidth: 820,
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 48), children: [
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [StatusChip(c.statut), const SizedBox(width: 8), Text(c.type, style: TextStyle(color: cs.onSurfaceVariant))]),
                  const SizedBox(height: 8),
                  InfoRow(Icons.phone_outlined, 'Téléphone', c.telephone),
                  if (c.email != null && c.email!.isNotEmpty) InfoRow(Icons.mail_outline, 'Courriel', c.email!),
                  InfoRow(Icons.place_outlined, 'Adresse', c.adresse),
                  if (c.instructions != null && c.instructions!.isNotEmpty) InfoRow(Icons.key_outlined, "Instructions d'accès", c.instructions!),
                  if (c.notes != null && c.notes!.isNotEmpty) InfoRow(Icons.lock_outline, 'Notes internes', c.notes!),
                  InfoRow(Icons.verified_user_outlined, 'Portail client', c.aUnCompte ? 'Compte actif' : 'Pas de compte'),
                  if (c.nbInterventions != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(children: [
                        Text('${c.nbInterventions} intervention(s) réalisée(s)'),
                        if (c.noteMoyenne != null) ...[const SizedBox(width: 12), Stars(c.noteMoyenne!.round()), Text('  ${c.noteMoyenne}')],
                      ]),
                    ),
                ]),
              ),
              const SectionTitle('Demandes'),
              if (c.demandes.isEmpty) const Text('Aucune demande.'),
              for (final d in c.demandes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Panel(
                    onTap: () async {
                      await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => DemandeDetailScreen(refDem: d['ref'] as String)));
                      await reload();
                    },
                    child: Row(children: [
                      Expanded(child: Text('${d['ref']} · ${fmtDateMedium(d['date'] as String)} · ${d['frequence']}', style: const TextStyle(fontWeight: FontWeight.w600))),
                      StatusChip(d['statut'] as String),
                    ]),
                  ),
                ),
            ]),
          ),
        );
      },
    );
  }
}

class ClientForm extends StatefulWidget {
  const ClientForm({super.key, this.existing});
  final ClientItem? existing;
  @override
  State<ClientForm> createState() => _ClientFormState();
}

class _ClientFormState extends State<ClientForm> {
  final _key = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _c;
  late String _type;
  late String _statut;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _c = {
      'prenom': TextEditingController(text: e?.prenom),
      'nom': TextEditingController(text: e?.nom),
      'telephone': TextEditingController(text: e?.telephone),
      'email': TextEditingController(text: e?.email),
      'adresse': TextEditingController(text: e?.adresse),
      'instructions': TextEditingController(text: e?.instructions),
      'notes': TextEditingController(text: e?.notes),
    };
    _type = e?.type ?? 'Résidentiel';
    _statut = e?.statut ?? 'Actif';
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  String? _req(String? v) => (v == null || v.trim().isEmpty) ? 'Champ obligatoire.' : null;
  String _t(String k) => _c[k]!.text.trim();

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    setState(() => _busy = true);
    final api = context.read<ApiClient>();
    final nav = Navigator.of(context);
    final body = {
      'prenom': _t('prenom'), 'nom': _t('nom'), 'telephone': _t('telephone'), 'email': _t('email'),
      'adresse': _t('adresse'), 'instructions': _t('instructions'), 'notes': _t('notes'), 'type': _type, 'statut': _statut,
    };
    try {
      if (widget.existing == null) {
        await api.post('/clients', body);
      } else {
        await api.put('/clients/${widget.existing!.id}', body);
      }
      nav.pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _key,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: TextFormField(controller: _c['prenom'], decoration: deco(context, 'Prénom'), validator: _req)),
              const SizedBox(width: 12),
              Expanded(child: TextFormField(controller: _c['nom'], decoration: deco(context, 'Nom'), validator: _req)),
            ]),
            const SizedBox(height: 12),
            TextFormField(controller: _c['telephone'], keyboardType: TextInputType.phone, decoration: deco(context, 'Téléphone', icon: Icons.phone_outlined), validator: (v) => (v == null || v.trim().length < 6) ? 'Numéro invalide.' : null),
            const SizedBox(height: 12),
            TextFormField(controller: _c['email'], keyboardType: TextInputType.emailAddress, decoration: deco(context, 'Courriel (facultatif)', icon: Icons.mail_outline), validator: (v) => (v == null || v.trim().isEmpty || v.contains('@')) ? null : 'Courriel invalide.'),
            const SizedBox(height: 12),
            TextFormField(controller: _c['adresse'], decoration: deco(context, 'Adresse', icon: Icons.place_outlined), validator: (v) => (v == null || v.trim().length < 5) ? 'Adresse trop courte.' : null),
            const SizedBox(height: 12),
            TextFormField(controller: _c['instructions'], decoration: deco(context, "Instructions d'accès (facultatif)", icon: Icons.key_outlined)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _type,
                  decoration: deco(context, 'Type'),
                  items: const [DropdownMenuItem(value: 'Résidentiel', child: Text('Résidentiel')), DropdownMenuItem(value: 'Commercial', child: Text('Commercial'))],
                  onChanged: (v) => setState(() => _type = v ?? _type),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _statut,
                  decoration: deco(context, 'Statut'),
                  items: const [DropdownMenuItem(value: 'Actif', child: Text('Actif')), DropdownMenuItem(value: 'Inactif', child: Text('Inactif'))],
                  onChanged: (v) => setState(() => _statut = v ?? _statut),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            TextFormField(controller: _c['notes'], maxLength: 255, decoration: deco(context, 'Notes internes (facultatif)', icon: Icons.lock_outline)),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Annuler')),
              const SizedBox(width: 8),
              FilledButton(onPressed: _busy ? null : _save, child: const Text('Enregistrer')),
            ]),
          ]),
        ),
      );
}
