import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';

const _palette = ['#10B981', '#E11D48', '#38BDF8', '#2563EB', '#A78BFA', '#F59E0B', '#EC4899', '#14B8A6', '#64748B'];

/// Catalogue : collections (Émeraude, Rubis, Diamant…) avec leur grille tarifaire, et services rattachés.
class CatalogueScreen extends StatefulWidget {
  const CatalogueScreen({super.key});
  @override
  State<CatalogueScreen> createState() => _CatalogueScreenState();
}

class _CatalogueScreenState extends State<CatalogueScreen> {
  int _version = 0;
  void _refresh() => setState(() => _version++);

  Future<void> _editCollection(BuildContext context, CollectionItem? c) async {
    final ok = await showFormDialog<bool>(context, title: c == null ? 'Nouvelle collection' : 'Modifier la collection', builder: (_) => _CollectionForm(existing: c));
    if (ok == true) _refresh();
  }

  Future<void> _editService(BuildContext context, CollectionItem col, ServiceItem? s) async {
    final ok = await showFormDialog<bool>(context, title: s == null ? 'Nouveau service' : 'Modifier le service', builder: (_) => _ServiceForm(collection: col, existing: s));
    if (ok == true) _refresh();
  }

  Future<void> _deleteService(BuildContext context, ServiceItem s) async {
    final yes = await confirmDialog(context, title: 'Supprimer ce service ?', message: s.libelle, confirmLabel: 'Supprimer', destructive: true);
    if (!yes || !context.mounted) return;
    try {
      await context.read<ApiClient>().delete('/services/${s.id}');
      _refresh();
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = context.read<ApiClient>();
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _editCollection(context, null), icon: const Icon(Icons.add), label: const Text('Collection')),
      body: AsyncView<List<CollectionItem>>(
        key: ValueKey(_version),
        load: () async => (await api.get('/collections') as List).cast<Json>().map(CollectionItem.fromJson).toList(),
        builder: (context, list, reload) => RefreshIndicator(
          onRefresh: reload,
          child: PageBody(
            maxWidth: 900,
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 96), children: [
              for (final c in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Panel(
                    accent: c.couleur,
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(c.nom, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                            Text(c.description, style: TextStyle(color: cs.onSurfaceVariant)),
                            if (c.grille != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text('${fmtMoney(c.grille!.tauxHoraire)} / h · minimum ${fmtMoney(c.grille!.minimum)}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                              ),
                          ]),
                        ),
                        IconButton(tooltip: 'Modifier la collection', icon: const Icon(Icons.edit_outlined), onPressed: () => _editCollection(context, c)),
                      ]),
                      const Divider(),
                      for (final s in c.services)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(s.libelle, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text('${s.type} · ${s.description}'),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(tooltip: 'Modifier', icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => _editService(context, c, s)),
                            IconButton(tooltip: 'Supprimer', icon: const Icon(Icons.delete_outline, size: 20), onPressed: () => _deleteService(context, s)),
                          ]),
                        ),
                      TextButton.icon(onPressed: () => _editService(context, c, null), icon: const Icon(Icons.add), label: const Text('Ajouter un service')),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _CollectionForm extends StatefulWidget {
  const _CollectionForm({this.existing});
  final CollectionItem? existing;
  @override
  State<_CollectionForm> createState() => _CollectionFormState();
}

class _CollectionFormState extends State<_CollectionForm> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _nom, _desc, _taux, _min;
  late String _color;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nom = TextEditingController(text: e?.nom);
    _desc = TextEditingController(text: e?.description);
    _taux = TextEditingController(text: e?.grille?.tauxHoraire.toStringAsFixed(2) ?? '40.00');
    _min = TextEditingController(text: e?.grille?.minimum.toStringAsFixed(2) ?? '0.00');
    _color = e?.couleurHex ?? _palette.first;
  }

  @override
  void dispose() {
    for (final c in [_nom, _desc, _taux, _min]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _num(String s) => double.tryParse(s.trim().replaceAll(',', '.'));
  String? _positive(String? v) => (_num(v ?? '') ?? -1) > 0 ? null : 'Montant > 0.';

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    setState(() => _busy = true);
    final api = context.read<ApiClient>();
    final nav = Navigator.of(context);
    final body = {'nom': _nom.text.trim(), 'description': _desc.text.trim(), 'couleur': _color, 'tauxHoraire': _num(_taux.text), 'minimum': _num(_min.text) ?? 0};
    try {
      if (widget.existing == null) {
        await api.post('/collections', body);
      } else {
        await api.put('/collections/${widget.existing!.id}', body);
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
            TextFormField(controller: _nom, decoration: deco(context, 'Nom'), validator: (v) => (v == null || v.trim().length < 2) ? 'Nom trop court.' : null),
            const SizedBox(height: 12),
            TextFormField(controller: _desc, decoration: deco(context, 'Description'), validator: (v) => (v == null || v.trim().isEmpty) ? 'Champ obligatoire.' : null),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: TextFormField(controller: _taux, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: deco(context, 'Taux horaire', suffix: r'$ / h'), validator: _positive)),
              const SizedBox(width: 12),
              Expanded(child: TextFormField(controller: _min, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: deco(context, 'Minimum', suffix: r'$'))),
            ]),
            const SizedBox(height: 16),
            const Text('Couleur dans le planning', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final h in _palette)
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => setState(() => _color = h),
                  child: Container(
                    width: 36, height: 36,
                    decoration: BoxDecoration(color: hexColor(h), shape: BoxShape.circle, border: Border.all(color: _color == h ? Theme.of(context).colorScheme.onSurface : Colors.transparent, width: 3)),
                    child: _color == h ? const Icon(Icons.check, color: Colors.white, size: 18) : null,
                  ),
                ),
            ]),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Annuler')),
              const SizedBox(width: 8),
              FilledButton(onPressed: _busy ? null : _save, child: const Text('Enregistrer')),
            ]),
          ]),
        ),
      );
}

class _ServiceForm extends StatefulWidget {
  const _ServiceForm({required this.collection, this.existing});
  final CollectionItem collection;
  final ServiceItem? existing;
  @override
  State<_ServiceForm> createState() => _ServiceFormState();
}

class _ServiceFormState extends State<_ServiceForm> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _libel, _desc;
  late String _type;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _libel = TextEditingController(text: widget.existing?.libelle);
    _desc = TextEditingController(text: widget.existing?.description);
    _type = widget.existing?.type ?? 'Résidentiel';
  }

  @override
  void dispose() {
    _libel.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    setState(() => _busy = true);
    final api = context.read<ApiClient>();
    final nav = Navigator.of(context);
    final body = {'libelle': _libel.text.trim(), 'description': _desc.text.trim(), 'type': _type, 'idCollect': widget.collection.id};
    try {
      if (widget.existing == null) {
        await api.post('/services', body);
      } else {
        await api.put('/services/${widget.existing!.id}', body);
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
            Align(alignment: Alignment.centerLeft, child: CollectionTag(widget.collection.nom, widget.collection.couleur)),
            const SizedBox(height: 12),
            TextFormField(controller: _libel, decoration: deco(context, 'Nom du service'), validator: (v) => (v == null || v.trim().length < 2) ? 'Nom trop court.' : null),
            const SizedBox(height: 12),
            TextFormField(controller: _desc, decoration: deco(context, 'Description'), validator: (v) => (v == null || v.trim().isEmpty) ? 'Champ obligatoire.' : null),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: deco(context, 'Type'),
              items: const [DropdownMenuItem(value: 'Résidentiel', child: Text('Résidentiel')), DropdownMenuItem(value: 'Commercial', child: Text('Commercial'))],
              onChanged: (v) => setState(() => _type = v ?? _type),
            ),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Annuler')),
              const SizedBox(width: 8),
              FilledButton(onPressed: _busy ? null : _save, child: const Text('Enregistrer')),
            ]),
          ]),
        ),
      );
}
