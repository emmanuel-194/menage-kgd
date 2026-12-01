import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';

const _frequences = ['Ponctuel', 'Hebdomadaire', 'Aux deux semaines', 'Mensuel', 'Autre'];

class _ClientData {
  _ClientData(this.demandes, this.interventions, this.collections);
  final List<DemandeItem> demandes;
  final List<InterventionItem> interventions; // du plus ancien au plus récent
  final List<CollectionItem> collections;
}

/// Portail client : accueil, demandes et rendez-vous.
class ClientHome extends StatefulWidget {
  const ClientHome({super.key});
  @override
  State<ClientHome> createState() => _ClientHomeState();
}

class _ClientHomeState extends State<ClientHome> {
  int _tab = 0;
  int _version = 0;

  Future<_ClientData> _load(ApiClient api) async {
    final d = (await api.get('/demandes') as List).cast<Json>().map(DemandeItem.fromJson).toList();
    final i = (await api.get('/interventions') as List).cast<Json>().map(InterventionItem.fromJson).toList();
    final c = (await api.get('/collections') as List).cast<Json>().map(CollectionItem.fromJson).toList();
    return _ClientData(d, i, c);
  }

  Future<void> _newRequest(BuildContext context) async {
    final ok = await showFormDialog<bool>(context, title: 'Soumission gratuite', builder: (_) => const _RequestForm());
    if (ok == true) {
      setState(() => _version++);
      if (context.mounted) showOk(context, 'Demande envoyée. Nous vous répondrons rapidement.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = context.read<ApiClient>();
    final session = context.watch<Session>();
    final prenom = session.user!.nomComplet.split(' ').first;
    return Scaffold(
      floatingActionButton: _tab == 1
          ? FloatingActionButton.extended(onPressed: () => _newRequest(context), icon: const Icon(Icons.add), label: const Text('Nouvelle demande'))
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Accueil'),
          NavigationDestination(icon: Icon(Icons.inbox_outlined), selectedIcon: Icon(Icons.inbox), label: 'Demandes'),
          NavigationDestination(icon: Icon(Icons.event_outlined), selectedIcon: Icon(Icons.event), label: 'Rendez-vous'),
        ],
      ),
      body: AsyncView<_ClientData>(
        key: ValueKey(_version),
        load: () => _load(api),
        builder: (context, data, reload) {
          final logout = HeroAction(icon: Icons.logout, tooltip: 'Se déconnecter', onPressed: session.logout);
          Widget page;
          switch (_tab) {
            case 0:
              page = _HomeTab(data: data, prenom: prenom, logout: logout, onNew: () => _newRequest(context), reload: reload, goTab: (i) => setState(() => _tab = i));
              break;
            case 1:
              page = _DemandesTab(data: data, logout: logout, reload: reload);
              break;
            default:
              page = _RdvTab(data: data, logout: logout, reload: reload);
          }
          return RefreshIndicator(onRefresh: reload, edgeOffset: 120, child: page);
        },
      ),
    );
  }
}

List<InterventionItem> _upcoming(List<InterventionItem> all) {
  final today = isoDate(DateTime.now());
  return all.where((i) => i.date.compareTo(today) >= 0 && i.statut != 'Annulée' && i.statut != 'Terminée').toList();
}

// ── Accueil ─────────────────────────────────────────────────────────────────
class _HomeTab extends StatelessWidget {
  const _HomeTab({required this.data, required this.prenom, required this.logout, required this.onNew, required this.reload, required this.goTab});
  final _ClientData data;
  final String prenom;
  final Widget logout;
  final VoidCallback onNew;
  final Future<void> Function() reload;
  final ValueChanged<int> goTab;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final proposals = data.demandes.where((d) => d.statut == 'Proposée').toList();
    final next = _upcoming(data.interventions);
    final toRate = data.interventions.where((i) => i.statut == 'Terminée' && i.satisfaction == null).toList();
    return ListView(padding: EdgeInsets.zero, children: [
      HeroHeader(
        eyebrow: 'Mon espace',
        title: 'Bonjour $prenom',
        subtitle: 'De catastrophique à éclatant, avec constance et rigueur.',
        actions: [logout],
      ),
      PageBody(
        maxWidth: 640,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _CtaCard(onTap: onNew),
            for (final d in proposals) ...[
              const SizedBox(height: 14),
              Panel(
                accent: statusColor('Proposée'),
                onTap: () async {
                  await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => ClientDemandeScreen(refDem: d.ref)));
                  await reload();
                },
                child: Row(children: [
                  const Icon(Icons.mark_email_unread_outlined, color: Color(0xFFD97706)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Une proposition vous attend', style: TextStyle(fontWeight: FontWeight.w800)),
                      Text('${d.ref}${d.montantFinal != null ? ' · ${fmtMoney(d.montantFinal!)}' : ''}', style: TextStyle(color: cs.onSurfaceVariant)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right),
                ]),
              ),
            ],
            if (next.isNotEmpty) ...[
              const SectionTitle('Prochain rendez-vous'),
              _RdvCard(i: next.first, onRated: reload, big: true),
              if (next.length > 1)
                Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => goTab(2), child: Text('Voir les ${next.length} rendez-vous'))),
            ],
            if (toRate.isNotEmpty) ...[
              const SectionTitle('Votre avis compte'),
              _RdvCard(i: toRate.last, onRated: reload),
            ],
            const SectionTitle('Nos collections'),
          ]),
        ),
      ),
      SizedBox(
        height: 168,
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
          scrollDirection: Axis.horizontal,
          itemCount: data.collections.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (context, k) => _GemCard(c: data.collections[k]),
        ),
      ),
      const SizedBox(height: 40),
    ]);
  }
}

class _CtaCard extends StatelessWidget {
  const _CtaCard({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Container(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Kgd.blue, Kgd.sky])),
          child: CustomPaint(
            painter: DiamondPainter(tint(Colors.white, 0.12)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Besoin d\'un ménage éclatant ?', style: serif(22, color: Colors.white)),
                const SizedBox(height: 6),
                Text('Décrivez votre besoin : soumission gratuite et réponse rapide.', style: TextStyle(color: tint(Colors.white, 0.9), height: 1.35)),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Kgd.blue),
                  onPressed: onTap,
                  icon: const Icon(Icons.add),
                  label: const Text('Faire une demande'),
                ),
              ]),
            ),
          ),
        ),
      );
}

class _GemCard extends StatelessWidget {
  const _GemCard({required this.c});
  final CollectionItem c;
  @override
  Widget build(BuildContext context) {
    final dark = Color.lerp(c.couleur, Colors.black, 0.4)!;
    return Container(
      width: 220,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [c.couleur, dark]),
        boxShadow: [BoxShadow(color: tint(c.couleur, 0.35), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.diamond_outlined, color: tint(Colors.white, 0.9), size: 26),
        const Spacer(),
        Text(c.nom, style: serif(22, color: Colors.white)),
        const SizedBox(height: 4),
        Text(c.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(color: tint(Colors.white, 0.9), fontSize: 13, height: 1.3)),
      ]),
    );
  }
}

// ── Demandes ────────────────────────────────────────────────────────────────
class _DemandesTab extends StatelessWidget {
  const _DemandesTab({required this.data, required this.logout, required this.reload});
  final _ClientData data;
  final Widget logout;
  final Future<void> Function() reload;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(padding: EdgeInsets.zero, children: [
      HeroHeader(compact: true, eyebrow: 'Suivi', title: 'Mes demandes', actions: [logout]),
      PageBody(
        maxWidth: 640,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 96),
          child: data.demandes.isEmpty
              ? const Padding(padding: EdgeInsets.only(top: 40), child: EmptyState(icon: Icons.inbox_outlined, title: 'Aucune demande', subtitle: 'Appuyez sur « Nouvelle demande » pour décrire votre besoin.'))
              : Column(children: [
                  for (final d in data.demandes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Panel(
                        accent: d.couleur,
                        onTap: () async {
                          await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => ClientDemandeScreen(refDem: d.ref)));
                          await reload();
                        },
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Text(d.ref, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                            const Spacer(),
                            Text(fmtDateMedium(d.date), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                          ]),
                          const SizedBox(height: 2),
                          Text(d.frequence + (d.collection != null ? ' · ${d.collection}' : ''), style: TextStyle(color: cs.onSurfaceVariant)),
                          const SizedBox(height: 14),
                          StatusSteps(d.statut),
                        ]),
                      ),
                    ),
                ]),
        ),
      ),
    ]);
  }
}

// ── Rendez-vous ─────────────────────────────────────────────────────────────
class _RdvTab extends StatelessWidget {
  const _RdvTab({required this.data, required this.logout, required this.reload});
  final _ClientData data;
  final Widget logout;
  final Future<void> Function() reload;

  @override
  Widget build(BuildContext context) {
    final up = _upcoming(data.interventions);
    final past = data.interventions.where((i) => !up.contains(i)).toList().reversed.toList();
    return ListView(padding: EdgeInsets.zero, children: [
      HeroHeader(compact: true, eyebrow: 'Agenda', title: 'Mes rendez-vous', actions: [logout]),
      PageBody(
        maxWidth: 640,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
          child: data.interventions.isEmpty
              ? const Padding(padding: EdgeInsets.only(top: 40), child: EmptyState(icon: Icons.event_outlined, title: 'Aucun rendez-vous', subtitle: 'Vos prochains services apparaîtront ici.'))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (up.isNotEmpty) ...[
                    const SectionTitle('À venir'),
                    for (final i in up) Padding(padding: const EdgeInsets.only(bottom: 12), child: _RdvCard(i: i, onRated: reload)),
                  ],
                  if (past.isNotEmpty) ...[
                    const SectionTitle('Passés'),
                    for (final i in past) Padding(padding: const EdgeInsets.only(bottom: 12), child: _RdvCard(i: i, onRated: reload)),
                  ],
                ]),
        ),
      ),
    ]);
  }
}

class _RdvCard extends StatelessWidget {
  const _RdvCard({required this.i, required this.onRated, this.big = false});
  final InterventionItem i;
  final Future<void> Function() onRated;
  final bool big;

  Future<void> _rate(BuildContext context) async {
    final r = await showFormDialog<Json>(context, title: 'Votre avis sur le service', builder: (_) => const _RateForm());
    if (r == null || !context.mounted) return;
    try {
      await context.read<ApiClient>().post('/interventions/${i.id}/notes', {'type': 'Satisfaction', ...r});
      if (context.mounted) showOk(context, 'Merci pour votre retour !');
      await onRated();
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Future<void> _respondAppointment(BuildContext context, String decision) async {
    final confirmer = decision == 'confirmer';
    final yes = await confirmDialog(
      context,
      title: confirmer ? 'Confirmer ce rendez-vous ?' : 'Annuler ce rendez-vous ?',
      message: confirmer
          ? 'La date et l’heure affichées seront confirmées.'
          : 'La direction sera informée de votre annulation.',
      confirmLabel: confirmer ? 'Confirmer' : 'Annuler le rendez-vous',
      destructive: !confirmer,
    );
    if (!yes || !context.mounted) return;
    try {
      await context.read<ApiClient>().post(
        '/interventions/${i.id}/repondre-rendezvous',
        {'decision': decision},
      );
      if (context.mounted) {
        showOk(context, confirmer ? 'Rendez-vous confirmé.' : 'Rendez-vous annulé.');
      }
      await onRated();
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Opacity(
      opacity: i.statut == 'Annulée' ? 0.55 : 1,
      child: Panel(
        padding: EdgeInsets.all(big ? 18 : 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            DateBlock(day: dayNum(i.date), month: monthAbbr(i.date), color: i.couleur, size: big ? 72 : 62),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(i.service, style: serif(big ? 20 : 17)),
                const SizedBox(height: 2),
                Text(fmtDateLong(i.date), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                Text('${i.heure} – ${i.fin}  ·  ${fmtHours(i.duree)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                if (i.employes.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text('Avec ${i.employes.map((e) => e.prenom).join(', ')}', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13))),
              ]),
            ),
            StatusChip(i.statut),
          ]),
          if (i.satisfaction != null) Padding(padding: const EdgeInsets.only(top: 10), child: Stars(i.satisfaction!)),
          if (i.statut == 'À confirmer' || i.statut == 'Confirmée') ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (i.statut == 'À confirmer')
                FilledButton.icon(
                  onPressed: () => _respondAppointment(context, 'confirmer'),
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Confirmer le rendez-vous'),
                ),
              OutlinedButton.icon(
                onPressed: () => _respondAppointment(context, 'annuler'),
                icon: const Icon(Icons.event_busy_outlined),
                label: const Text('Annuler'),
              ),
            ]),
          ],
          if (i.statut == 'Terminée' && i.satisfaction == null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: () => _rate(context), icon: const Icon(Icons.star_rounded), label: const Text('Noter ce service'))),
            ),
        ]),
      ),
    );
  }
}

class _RateForm extends StatefulWidget {
  const _RateForm();
  @override
  State<_RateForm> createState() => _RateFormState();
}

class _RateFormState extends State<_RateForm> {
  int _stars = 0;
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          StarPicker(value: _stars, onChanged: (v) => setState(() => _stars = v)),
          const SizedBox(height: 8),
          TextField(controller: _text, maxLines: 3, maxLength: 255, decoration: deco(context, 'Commentaire (facultatif)')),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Plus tard')),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _stars == 0 ? null : () => Navigator.pop<Json>(context, {'note': _stars, 'contenu': _text.text.trim()}),
              child: const Text('Envoyer'),
            ),
          ]),
        ]),
      );
}

class _RequestForm extends StatefulWidget {
  const _RequestForm();
  @override
  State<_RequestForm> createState() => _RequestFormState();
}

class _RequestFormState extends State<_RequestForm> {
  final _key = GlobalKey<FormState>();
  final _desc = TextEditingController();
  String _freq = _frequences.first;
  bool _busy = false;

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_key.currentState!.validate()) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    try {
      await context.read<ApiClient>().post('/demandes', {'frequence': _freq, 'description': _desc.text.trim()});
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
              initialValue: _freq,
              decoration: deco(context, 'Fréquence souhaitée', icon: Icons.repeat),
              items: [for (final f in _frequences) DropdownMenuItem(value: f, child: Text(f))],
              onChanged: (v) => setState(() => _freq = v ?? _freq),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _desc,
              maxLines: 4,
              maxLength: 500,
              decoration: deco(context, 'Votre besoin (surface, pièces, attentes particulières)'),
              validator: (v) => (v == null || v.trim().length < 5) ? 'Décrivez brièvement votre besoin.' : null,
            ),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Annuler')),
              const SizedBox(width: 8),
              FilledButton(onPressed: _busy ? null : _send, child: const Text('Envoyer')),
            ]),
          ]),
        ),
      );
}

// ── Détail d'une demande ────────────────────────────────────────────────────
class ClientDemandeScreen extends StatelessWidget {
  const ClientDemandeScreen({super.key, required this.refDem});
  final String refDem;

  @override
  Widget build(BuildContext context) {
    final api = context.read<ApiClient>();
    return Scaffold(
      appBar: AppBar(title: Text(refDem)),
      body: AsyncView<DemandeItem>(
        load: () async => DemandeItem.fromJson(await api.get('/demandes/$refDem') as Json),
        builder: (context, d, reload) => PageBody(maxWidth: 640, child: _DemandeBody(d: d, reload: reload)),
      ),
    );
  }
}

class _DemandeBody extends StatelessWidget {
  const _DemandeBody({required this.d, required this.reload});
  final DemandeItem d;
  final Future<void> Function() reload;

  String get _message {
    switch (d.statut) {
      case 'Reçue':
        return 'Votre demande est en cours d\'analyse par notre équipe.';
      case 'Proposée':
        return 'Nous vous proposons le service ci-dessous. Acceptez-vous ?';
      case 'Acceptée':
        return 'Merci ! Nous planifions votre service et vous confirmerons la date.';
      case 'Refusée':
        return 'Vous avez refusé cette proposition.';
      default:
        return 'Nous ne pouvons pas donner suite à cette demande.';
    }
  }

  Future<void> _respond(BuildContext context, bool accept) async {
    final yes = await confirmDialog(context,
        title: accept ? 'Accepter la proposition ?' : 'Refuser la proposition ?',
        message: accept ? 'Nous pourrons alors planifier votre service.' : 'La demande sera clôturée.',
        confirmLabel: accept ? 'Accepter' : 'Refuser',
        destructive: !accept);
    if (!yes || !context.mounted) return;
    try {
      await context.read<ApiClient>().post('/demandes/${d.ref}/repondre', {'decision': accept ? 'accepter' : 'refuser'});
      await reload();
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 48), children: [
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          StatusSteps(d.statut),
          const SizedBox(height: 18),
          Text(_message, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.35)),
          if (d.statut == 'Rejetée' && d.motifRejet != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Motif : ${d.motifRejet}')),
          if (d.montantFinal != null) ...[
            const SizedBox(height: 14),
            Text('Tarif proposé', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
            Text(fmtMoney(d.montantFinal!), style: serif(34, weight: FontWeight.w800)),
          ],
          if (d.collection != null && d.statut != 'Reçue') Padding(padding: const EdgeInsets.only(top: 8), child: CollectionTag(d.collection!, d.couleur ?? cs.primary)),
        ]),
      ),
      if (d.statut == 'Proposée') ...[
        const SizedBox(height: 16),
        FilledButton.icon(onPressed: () => _respond(context, true), icon: const Icon(Icons.check), label: const Text('Accepter la proposition')),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: () => _respond(context, false), icon: const Icon(Icons.close), label: const Text('Refuser')),
      ],
      const SectionTitle('Votre demande'),
      Panel(
        child: Column(children: [
          InfoRow(Icons.event, 'Envoyée le', fmtDateLong(d.date)),
          InfoRow(Icons.repeat, 'Fréquence', d.frequence),
          if ((d.description ?? '').isNotEmpty) InfoRow(Icons.notes, 'Votre besoin', d.description!),
        ]),
      ),
      if (d.interventions.isNotEmpty) ...[
        const SectionTitle('Rendez-vous'),
        for (final i in d.interventions)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Panel(
              child: Row(children: [
                DateBlock(day: dayNum(i['date'] as String), month: monthAbbr(i['date'] as String), color: cs.primary, size: 54),
                const SizedBox(width: 14),
                Expanded(child: Text('${fmtDateMedium(i['date'] as String)} · ${i['heure']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                StatusChip(i['statut'] as String),
              ]),
            ),
          ),
      ],
    ]);
  }
}
