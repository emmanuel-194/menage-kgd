import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import '../shared/availability_screen.dart';

class EmployesScreen extends StatefulWidget {
  const EmployesScreen({super.key});
  @override
  State<EmployesScreen> createState() => _EmployesScreenState();
}

class _EmployesScreenState extends State<EmployesScreen> {
  int _version = 0;

  Future<void> _edit(BuildContext context, EmployeeItem? e) async {
    final ok = await showFormDialog<bool>(context, title: e == null ? 'Nouvel employé' : 'Modifier l\'employé', builder: (_) => _EmployeeForm(existing: e));
    if (ok == true) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    final api = context.read<ApiClient>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _edit(context, null), icon: const Icon(Icons.person_add_alt), label: const Text('Nouvel employé')),
      body: AsyncView<List<EmployeeItem>>(
        key: ValueKey(_version),
        load: () async => (await api.get('/employes') as List).cast<Json>().map(EmployeeItem.fromJson).toList(),
        builder: (context, list, reload) {
          if (list.isEmpty) return const EmptyState(icon: Icons.badge_outlined, title: 'Aucun employé');
          return RefreshIndicator(
            onRefresh: reload,
            child: PageBody(
              maxWidth: 900,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final e = list[i];
                  final cs = Theme.of(context).colorScheme;
                  return Panel(
                    child: Row(children: [
                      Avatar(initials(e.prenom, e.nom), color: e.couleur),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(e.nomComplet, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text('${e.service} · ${e.telephone}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                          const SizedBox(height: 4),
                          Wrap(spacing: 8, children: [CollectionTag(e.collection, e.couleur), StatusChip(e.etat), if (e.compteStatut == 'Inactif') const StatusChip('Inactif')]),
                        ]),
                      ),
                      IconButton(
                        tooltip: 'Disponibilités',
                        icon: const Icon(Icons.event_available_outlined),
                        onPressed: () => Navigator.push<void>(context, MaterialPageRoute(builder: (_) => AvailabilityScreen(employeId: e.id, title: 'Disponibilités — ${e.nomComplet}'))),
                      ),
                      IconButton(tooltip: 'Modifier', icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(context, e)),
                    ]),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class _EmployeeForm extends StatefulWidget {
  const _EmployeeForm({this.existing});
  final EmployeeItem? existing;
  @override
  State<_EmployeeForm> createState() => _EmployeeFormState();
}

class _EmployeeFormState extends State<_EmployeeForm> {
  final _key = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _c;
  String _etat = 'Actif';
  String? _serviceId;
  bool _compteActif = true;
  bool _busy = false;
  late final Future<List<CollectionItem>> _cols;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _c = {
      'prenom': TextEditingController(text: e?.prenom),
      'nom': TextEditingController(text: e?.nom),
      'telephone': TextEditingController(text: e?.telephone),
      'email': TextEditingController(text: e?.email),
      'motDePasse': TextEditingController(),
    };
    _etat = e?.etat ?? 'Actif';
    _serviceId = e?.idServ;
    _compteActif = e?.compteStatut != 'Inactif';
    _cols = context.read<ApiClient>().get('/collections').then((r) => (r as List).cast<Json>().map(CollectionItem.fromJson).toList());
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
      'etat': _etat, 'idServ': _serviceId,
    };
    try {
      if (widget.existing == null) {
        await api.post('/employes', {...body, 'motDePasse': _c['motDePasse']!.text});
      } else {
        await api.put('/employes/${widget.existing!.id}', {...body, 'compteActif': _compteActif});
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
  Widget build(BuildContext context) => FutureBuilder<List<CollectionItem>>(
        future: _cols,
        builder: (context, snap) {
          if (snap.hasError) return ErrorState(error: snap.error!);
          if (!snap.hasData) return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
          return Form(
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
                TextFormField(controller: _c['email'], keyboardType: TextInputType.emailAddress, decoration: deco(context, 'Courriel (identifiant de connexion)', icon: Icons.mail_outline), validator: (v) => (v == null || !v.contains('@')) ? 'Courriel invalide.' : null),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _serviceId,
                  isExpanded: true,
                  decoration: deco(context, 'Service principal'),
                  items: [
                    for (final c in snap.data!)
                      for (final s in c.services) DropdownMenuItem(value: s.id, child: Text('${c.nom} — ${s.libelle}', overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (v) => setState(() => _serviceId = v),
                  validator: (v) => v == null ? 'Choisissez un service.' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _etat,
                  decoration: deco(context, 'État'),
                  items: const [DropdownMenuItem(value: 'Actif', child: Text('Actif')), DropdownMenuItem(value: 'En congé', child: Text('En congé')), DropdownMenuItem(value: 'Absent', child: Text('Absent'))],
                  onChanged: (v) => setState(() => _etat = v ?? _etat),
                ),
                const SizedBox(height: 12),
                if (widget.existing == null)
                  TextFormField(controller: _c['motDePasse'], obscureText: true, decoration: deco(context, 'Mot de passe provisoire (8 caractères min.)', icon: Icons.lock_outline), validator: (v) => (v == null || v.length < 8) ? '8 caractères minimum.' : null)
                else
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Compte de connexion actif'), value: _compteActif, onChanged: (v) => setState(() => _compteActif = v), activeThumbColor: Kgd.green),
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
