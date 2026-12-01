import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import 'intervention_detail_screen.dart';
import 'intervention_form_screen.dart';

const _proprietes = ['Appartement', 'Condo', 'Maison', 'Commerce', 'Bureau'];
const _etats = ['Propre', 'Normal', 'Sale', 'Très sale'];
const _complexites = ['Simple', 'Moyenne', 'Élevée'];

class _Data {
  _Data(this.demande, this.collections);
  final DemandeItem demande;
  final List<CollectionItem> collections;
}

class DemandeDetailScreen extends StatelessWidget {
  const DemandeDetailScreen({super.key, required this.refDem});
  final String refDem;

  Future<_Data> _load(ApiClient api) async {
    final d = DemandeItem.fromJson(await api.get('/demandes/$refDem') as Json);
    final cols = (await api.get('/collections') as List).cast<Json>().map(CollectionItem.fromJson).toList();
    return _Data(d, cols);
  }

  @override
  Widget build(BuildContext context) {
    final api = context.read<ApiClient>();
    return Scaffold(
      appBar: AppBar(title: Text(refDem)),
      body: AsyncView<_Data>(
        load: () => _load(api),
        builder: (context, data, reload) => RefreshIndicator(
          onRefresh: reload,
          child: PageBody(maxWidth: 820, child: _Body(data: data, reload: reload)),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.data, required this.reload});
  final _Data data;
  final Future<void> Function() reload;

  DemandeItem get d => data.demande;

  Future<void> _run(BuildContext context, Future<dynamic> Function() action, String ok) async {
    try {
      await action();
      if (context.mounted) showOk(context, ok);
      await reload();
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Future<void> _estimate(BuildContext context) async {
    final result = await showFormDialog<Json>(context, title: 'Estimation préliminaire', builder: (_) => _EstimateForm(demande: d, collections: data.collections));
    if (result != null && context.mounted) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Estimation calculée'),
          content: Text('${fmtMoney(result['montantEstime'] as num)} pour environ ${fmtHours(result['heuresEstimees'] as num)}.\n\n'
              'Ce montant est préliminaire : il doit être validé avant d\'être proposé au client.'),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );
      await reload();
    }
  }

  Future<void> _propose(BuildContext context) async {
    final ok = await showFormDialog<bool>(context, title: 'Proposer au client', builder: (_) => _ProposeForm(demande: d, collections: data.collections));
    if (ok == true) {
      if (context.mounted) showOk(context, 'Proposition enregistrée.');
      await reload();
    }
  }

  Future<void> _reject(BuildContext context) async {
    final motif = await promptText(context, title: 'Rejeter la demande', label: 'Motif communiqué au client', confirmLabel: 'Rejeter', minLength: 5);
    if (motif == null || !context.mounted) return;
    await _run(context, () => context.read<ApiClient>().post('/demandes/$refDem/rejeter', {'motif': motif}), 'Demande rejetée.');
  }

  String get refDem => d.ref;

  Future<void> _respond(BuildContext context, bool accept) async {
    final yes = await confirmDialog(
      context,
      title: accept ? 'Le client accepte ?' : 'Le client refuse ?',
      message: accept ? 'La demande passera à « Acceptée » et pourra être planifiée.' : 'La demande passera à « Refusée ».',
      confirmLabel: accept ? 'Accepté' : 'Refusé',
      destructive: !accept,
    );
    if (!yes || !context.mounted) return;
    await _run(context, () => context.read<ApiClient>().post('/demandes/$refDem/repondre', {'decision': accept ? 'accepter' : 'refuser'}), accept ? 'Demande acceptée.' : 'Demande refusée.');
  }

  Future<void> _plan(BuildContext context) async {
    await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => InterventionFormScreen(demande: d)));
    await reload();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 48), children: [
      Row(children: [
        StatusChip(d.statut),
        const SizedBox(width: 10),
        Text('Reçue le ${fmtDateLong(d.date)}', style: TextStyle(color: cs.onSurfaceVariant)),
      ]),
      const SizedBox(height: 12),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(d.clientComplet, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          if (d.clientTelephone != null) InfoRow(Icons.phone_outlined, 'Téléphone', d.clientTelephone!),
          if (d.clientAdresse != null) InfoRow(Icons.place_outlined, 'Adresse', d.clientAdresse!),
          InfoRow(Icons.repeat, 'Fréquence', d.frequence),
          if (d.description != null && d.description!.isNotEmpty) InfoRow(Icons.notes, 'Besoin exprimé', d.description!),
          if (d.collection != null)
            Padding(padding: const EdgeInsets.only(top: 8), child: CollectionTag(d.collection!, d.couleur ?? cs.primary)),
        ]),
      ),
      if (d.statut == 'Rejetée' && d.motifRejet != null) ...[
        const SectionTitle('Motif du rejet'),
        Panel(child: Text(d.motifRejet!)),
      ],
      if (d.estimations.isNotEmpty) ...[
        const SectionTitle('Estimations'),
        for (final e in d.estimations)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Panel(
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${e['typePropriete']} · ${e['superficie']} m² · ${e['nbPieces']} pièces · ${e['nbSallesBain']} s. de bain',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text('État ${(e['etatGeneral'] as String).toLowerCase()} · complexité ${(e['complexite'] as String).toLowerCase()}',
                        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                  ]),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(fmtMoney(e['montantEstime'] as num), style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(e['montantFinal'] == null ? 'préliminaire' : 'proposé : ${fmtMoney(e['montantFinal'] as num)}',
                      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                ]),
              ]),
            ),
          ),
      ],
      const SectionTitle('Actions'),
      Wrap(spacing: 10, runSpacing: 10, children: [
        if (d.statut == 'Reçue') ...[
          OutlinedButton.icon(onPressed: () => _estimate(context), icon: const Icon(Icons.calculate_outlined), label: const Text('Calculer une estimation')),
          FilledButton.icon(
            onPressed: d.estimations.isEmpty ? null : () => _propose(context),
            icon: const Icon(Icons.send_outlined),
            label: const Text('Proposer au client'),
          ),
          OutlinedButton.icon(
            onPressed: () => _reject(context),
            style: OutlinedButton.styleFrom(foregroundColor: cs.error),
            icon: const Icon(Icons.block),
            label: const Text('Rejeter'),
          ),
        ],
        if (d.statut == 'Proposée') ...[
          FilledButton.icon(onPressed: () => _respond(context, true), icon: const Icon(Icons.check), label: const Text('Le client accepte')),
          OutlinedButton.icon(onPressed: () => _respond(context, false), icon: const Icon(Icons.close), label: const Text('Le client refuse')),
        ],
        if (d.statut == 'Acceptée')
          FilledButton.icon(onPressed: () => _plan(context), icon: const Icon(Icons.event_available), label: const Text('Planifier une intervention')),
        if (d.statut == 'Rejetée' || d.statut == 'Refusée')
          Text('Cette demande est clôturée.', style: TextStyle(color: cs.onSurfaceVariant)),
      ]),
      if (d.statut == 'Reçue' && d.estimations.isEmpty)
        Padding(padding: const EdgeInsets.only(top: 8), child: Text('Calculez d\'abord une estimation pour pouvoir proposer un tarif.', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13))),
      if (d.statut == 'Proposée' && d.montantFinal != null)
        Padding(padding: const EdgeInsets.only(top: 8), child: Text('Tarif proposé : ${fmtMoney(d.montantFinal!)}', style: const TextStyle(fontWeight: FontWeight.w700))),
      if (d.interventions.isNotEmpty) ...[
        const SectionTitle('Interventions'),
        for (final i in d.interventions)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Panel(
              onTap: () async {
                await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => InterventionDetailScreen(id: i['id'] as String)));
                await reload();
              },
              child: Row(children: [
                Expanded(child: Text('${fmtDateMedium(i['date'] as String)} · ${i['heure']}', style: const TextStyle(fontWeight: FontWeight.w600))),
                StatusChip(i['statut'] as String),
                const Icon(Icons.chevron_right),
              ]),
            ),
          ),
      ],
    ]);
  }
}

class _EstimateForm extends StatefulWidget {
  const _EstimateForm({required this.demande, required this.collections});
  final DemandeItem demande;
  final List<CollectionItem> collections;
  @override
  State<_EstimateForm> createState() => _EstimateFormState();
}

class _EstimateFormState extends State<_EstimateForm> {
  final _key = GlobalKey<FormState>();
  final _sup = TextEditingController();
  final _pieces = TextEditingController(text: '4');
  final _sdb = TextEditingController(text: '1');
  final _besoins = TextEditingController();
  String _type = 'Maison';
  String _etat = 'Normal';
  String _comp = 'Simple';
  String? _collection;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _collection = widget.demande.collectionId;
    if (widget.demande.clientType == 'Commercial') _type = 'Commerce';
  }

  @override
  void dispose() {
    for (final c in [_sup, _pieces, _sdb, _besoins]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _int(String? v, {int min = 0}) {
    final n = int.tryParse((v ?? '').trim());
    return (n == null || n < min) ? 'Nombre entier ≥ $min.' : null;
  }

  Future<void> _go() async {
    if (!_key.currentState!.validate()) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    try {
      final r = await context.read<ApiClient>().post('/demandes/${widget.demande.ref}/estimation', {
        'typePropriete': _type,
        'superficie': int.parse(_sup.text.trim()),
        'nbPieces': int.parse(_pieces.text.trim()),
        'nbSallesBain': int.parse(_sdb.text.trim()),
        'etatGeneral': _etat,
        'complexite': _comp,
        if (_besoins.text.trim().isNotEmpty) 'besoinsPart': _besoins.text.trim(),
        if (_collection != null) 'idCollect': _collection,
      });
      nav.pop(r as Json);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showError(context, e);
      }
    }
  }

  Widget _dd(String label, String value, List<String> items, ValueChanged<String> on) => DropdownButtonFormField<String>(
        initialValue: value,
        decoration: deco(context, label),
        items: [for (final i in items) DropdownMenuItem(value: i, child: Text(i))],
        onChanged: (v) => on(v ?? value),
      );

  @override
  Widget build(BuildContext context) => Form(
        key: _key,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _dd('Type de propriété', _type, _proprietes, (v) => setState(() => _type = v)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: TextFormField(controller: _sup, keyboardType: TextInputType.number, decoration: deco(context, 'Superficie', suffix: 'm²'), validator: (v) => _int(v, min: 1))),
              const SizedBox(width: 12),
              Expanded(child: TextFormField(controller: _pieces, keyboardType: TextInputType.number, decoration: deco(context, 'Pièces'), validator: _int)),
              const SizedBox(width: 12),
              Expanded(child: TextFormField(controller: _sdb, keyboardType: TextInputType.number, decoration: deco(context, 'Salles de bain'), validator: _int)),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _dd('État général', _etat, _etats, (v) => setState(() => _etat = v))),
              const SizedBox(width: 12),
              Expanded(child: _dd('Complexité', _comp, _complexites, (v) => setState(() => _comp = v))),
            ]),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              initialValue: _collection,
              isExpanded: true,
              decoration: deco(context, 'Collection (pour la grille tarifaire)'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('Grille par défaut')),
                for (final c in widget.collections) DropdownMenuItem<String?>(value: c.id, child: Text(c.nom)),
              ],
              onChanged: (v) => setState(() => _collection = v),
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _besoins, maxLength: 255, decoration: deco(context, 'Besoins particuliers (facultatif)')),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Annuler')),
              const SizedBox(width: 8),
              FilledButton(onPressed: _busy ? null : _go, child: const Text('Calculer')),
            ]),
          ]),
        ),
      );
}

class _ProposeForm extends StatefulWidget {
  const _ProposeForm({required this.demande, required this.collections});
  final DemandeItem demande;
  final List<CollectionItem> collections;
  @override
  State<_ProposeForm> createState() => _ProposeFormState();
}

class _ProposeFormState extends State<_ProposeForm> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _amount;
  String? _collection;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final est = widget.demande.estimations.isNotEmpty ? widget.demande.estimations.first['montantEstime'] as num : null;
    _amount = TextEditingController(text: est?.toStringAsFixed(2) ?? '');
    _collection = widget.demande.collectionId;
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (!_key.currentState!.validate()) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    try {
      await context.read<ApiClient>().post('/demandes/${widget.demande.ref}/proposer', {
        'idCollect': _collection,
        'montantFinal': double.parse(_amount.text.trim().replaceAll(',', '.')),
      });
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
            DropdownButtonFormField<String>(
              initialValue: _collection,
              isExpanded: true,
              decoration: deco(context, 'Collection retenue'),
              items: [
                for (final c in widget.collections)
                  DropdownMenuItem(value: c.id, child: Row(children: [CollectionTag(c.nom, c.couleur), const SizedBox(width: 8), Expanded(child: Text(c.description, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)))])),
              ],
              onChanged: (v) => setState(() => _collection = v),
              validator: (v) => v == null ? 'Choisissez une collection.' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: deco(context, 'Tarif proposé (validé par la direction)', suffix: r'$', icon: Icons.payments_outlined),
              validator: (v) {
                final n = double.tryParse((v ?? '').trim().replaceAll(',', '.'));
                return (n == null || n <= 0) ? 'Entrez un montant valide.' : null;
              },
            ),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Annuler')),
              const SizedBox(width: 8),
              FilledButton(onPressed: _busy ? null : _go, child: const Text('Envoyer la proposition')),
            ]),
          ]),
        ),
      );
}
