import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import '../shared/availability_screen.dart';

Future<void> _openUrl(String url) async {
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {/* rien à ouvrir sur cet appareil */}
}

String _mapsUrl(String address) => Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': address}).toString();

bool _active(InterventionItem i) => i.statut != 'Annulée' && i.statut != 'Terminée';

/// Espace Employé : journée en cours, prochaines interventions, historique.
class EmployeeHome extends StatefulWidget {
  const EmployeeHome({super.key});
  @override
  State<EmployeeHome> createState() => _EmployeeHomeState();
}

class _EmployeeHomeState extends State<EmployeeHome> {
  int _tab = 0;
  int _version = 0;

  Future<List<InterventionItem>> _load(ApiClient api) async {
    final now = DateTime.now();
    final q = {'from': isoDate(now.subtract(const Duration(days: 30))), 'to': isoDate(now.add(const Duration(days: 60)))};
    return (await api.get('/interventions', query: q) as List).cast<Json>().map(InterventionItem.fromJson).toList();
  }

  Future<void> _open(BuildContext context, InterventionItem i) async {
    await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => EmployeeInterventionScreen(id: i.id)));
    if (mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    final api = context.read<ApiClient>();
    final session = context.watch<Session>();
    final user = session.user!;
    final actions = <Widget>[
      HeroAction(
        icon: Icons.event_available_outlined,
        tooltip: 'Mes disponibilités',
        onPressed: () => Navigator.push<void>(context, MaterialPageRoute(builder: (_) => AvailabilityScreen(employeId: user.employeId!))),
      ),
      HeroAction(icon: Icons.logout, tooltip: 'Se déconnecter', onPressed: session.logout),
    ];
    return Scaffold(
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today), label: "Aujourd'hui"),
          NavigationDestination(icon: Icon(Icons.date_range_outlined), selectedIcon: Icon(Icons.date_range), label: 'À venir'),
          NavigationDestination(icon: Icon(Icons.history), selectedIcon: Icon(Icons.history_toggle_off), label: 'Historique'),
        ],
      ),
      body: AsyncView<List<InterventionItem>>(
        key: ValueKey(_version),
        load: () => _load(api),
        builder: (context, all, reload) {
          final today = isoDate(DateTime.now());
          Widget page;
          switch (_tab) {
            case 0:
              page = _TodayTab(all: all, today: today, prenom: user.nomComplet.split(' ').first, actions: actions, onOpen: (i) => _open(context, i), reload: reload);
              break;
            case 1:
              page = _UpcomingTab(items: all.where((i) => _active(i) && i.date.compareTo(today) > 0).toList(), actions: actions, onOpen: (i) => _open(context, i));
              break;
            default:
              page = _HistoryTab(items: all.where((i) => i.statut == 'Terminée').toList().reversed.toList(), actions: actions, onOpen: (i) => _open(context, i));
          }
          return RefreshIndicator(onRefresh: reload, edgeOffset: 120, child: page);
        },
      ),
    );
  }
}

// ── Aujourd'hui ─────────────────────────────────────────────────────────────
class _TodayTab extends StatelessWidget {
  const _TodayTab({required this.all, required this.today, required this.prenom, required this.actions, required this.onOpen, required this.reload});
  final List<InterventionItem> all;
  final String today, prenom;
  final List<Widget> actions;
  final void Function(InterventionItem) onOpen;
  final Future<void> Function() reload;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final todays = all.where((i) => i.date == today && i.statut != 'Annulée').toList();
    final overdue = all.where((i) => _active(i) && i.date.compareTo(today) < 0).toList();
    final done = todays.where((i) => i.statut == 'Terminée').length;
    final queue = [...overdue, ...todays.where(_active)];
    final next = queue.isEmpty ? null : queue.first;
    final later = queue.length > 1 ? queue.sublist(1) : <InterventionItem>[];
    final finished = todays.where((i) => i.statut == 'Terminée').toList();

    String subtitle;
    if (todays.isEmpty && overdue.isEmpty) {
      subtitle = 'Aucune intervention prévue aujourd\'hui.';
    } else if (queue.isEmpty) {
      subtitle = 'Journée terminée, bravo !';
    } else {
      subtitle = '${queue.length} intervention${queue.length > 1 ? 's' : ''} à faire';
    }

    return ListView(padding: EdgeInsets.zero, children: [
      HeroHeader(
        eyebrow: fmtDay(DateTime.now()),
        title: 'Bonjour $prenom',
        subtitle: subtitle,
        actions: actions,
        child: todays.isEmpty
            ? null
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$done sur ${todays.length} terminée${todays.length > 1 ? 's' : ''}', style: TextStyle(color: tint(Colors.white, 0.85), fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    minHeight: 8,
                    value: done / todays.length,
                    backgroundColor: tint(Colors.white, 0.2),
                    valueColor: const AlwaysStoppedAnimation(Kgd.green),
                  ),
                ),
              ]),
      ),
      PageBody(
        maxWidth: 640,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (next != null) ...[
              Text(next.statut == 'En cours' ? 'EN COURS' : 'PROCHAINE INTERVENTION', style: TextStyle(fontSize: 12, letterSpacing: 1.4, fontWeight: FontWeight.w800, color: cs.onSurfaceVariant)),
              const SizedBox(height: 10),
              _NextCard(i: next, isToday: next.date == today, onOpen: () => onOpen(next), reload: reload),
            ] else if (todays.isNotEmpty)
              Panel(
                child: Row(children: [
                  const Icon(Icons.celebration_outlined, color: Kgd.green, size: 32),
                  const SizedBox(width: 14),
                  Expanded(child: Text('Toutes vos interventions du jour sont terminées. Merci pour votre travail !', style: serif(17, weight: FontWeight.w600))),
                ]),
              )
            else
              const Padding(padding: EdgeInsets.only(top: 24), child: EmptyState(icon: Icons.wb_sunny_outlined, title: 'Journée libre', subtitle: 'Consultez l\'onglet « À venir » pour la suite.')),
            if (later.isNotEmpty) ...[
              const SectionTitle('Plus tard'),
              for (final i in later) Padding(padding: const EdgeInsets.only(bottom: 10), child: _Tile(i: i, onTap: () => onOpen(i), showDate: i.date != today)),
            ],
            if (finished.isNotEmpty) ...[
              const SectionTitle('Terminées aujourd\'hui'),
              for (final i in finished) Padding(padding: const EdgeInsets.only(bottom: 10), child: _Tile(i: i, onTap: () => onOpen(i))),
            ],
          ]),
        ),
      ),
    ]);
  }
}

class _NextCard extends StatefulWidget {
  const _NextCard({required this.i, required this.isToday, required this.onOpen, required this.reload});
  final InterventionItem i;
  final bool isToday;
  final VoidCallback onOpen;
  final Future<void> Function() reload;
  @override
  State<_NextCard> createState() => _NextCardState();
}

class _NextCardState extends State<_NextCard> {
  bool _busy = false;

  Future<void> _start() async {
    setState(() => _busy = true);
    try {
      await context.read<ApiClient>().post('/interventions/${widget.i.id}/demarrer');
      if (mounted) showOk(context, 'Intervention démarrée.');
      await widget.reload();
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.i;
    final cs = Theme.of(context).colorScheme;
    final overdue = i.date.compareTo(isoDate(DateTime.now())) < 0;
    return Panel(
      accent: i.couleur,
      padding: const EdgeInsets.all(18),
      onTap: widget.onOpen,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(i.heure, style: serif(44, weight: FontWeight.w800, height: 1)),
          const SizedBox(width: 8),
          Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('→ ${i.fin}', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 16))),
          const Spacer(),
          StatusChip(i.statut),
        ]),
        if (overdue) Padding(padding: const EdgeInsets.only(top: 6), child: Text('En retard · prévue le ${fmtDateMedium(i.date)}', style: TextStyle(color: cs.error, fontWeight: FontWeight.w700))),
        const SizedBox(height: 12),
        Text(i.service, style: serif(20)),
        const SizedBox(height: 2),
        Text(i.clientComplet, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.place_outlined, size: 18, color: cs.onSurfaceVariant),
          const SizedBox(width: 6),
          Expanded(child: Text(i.adresse)),
        ]),
        if ((i.consignes ?? '').isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: tint(const Color(0xFFF59E0B), 0.14), borderRadius: BorderRadius.circular(12)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.info_outline, size: 18, color: Color(0xFFB45309)),
              const SizedBox(width: 8),
              Expanded(child: Text(i.consignes!)),
            ]),
          ),
        const SizedBox(height: 16),
        Row(children: [
          if (i.clientTelephone != null)
            Expanded(child: OutlinedButton.icon(onPressed: () => _openUrl('tel:${i.clientTelephone}'), icon: const Icon(Icons.phone_outlined, size: 18), label: const Text('Appeler'))),
          if (i.clientTelephone != null) const SizedBox(width: 10),
          Expanded(child: OutlinedButton.icon(onPressed: () => _openUrl(_mapsUrl(i.adresse)), icon: const Icon(Icons.directions_outlined, size: 18), label: const Text('Itinéraire'))),
        ]),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: i.statut == 'Confirmée' && widget.isToday
              ? FilledButton.icon(onPressed: _busy ? null : _start, icon: const Icon(Icons.play_arrow_rounded), label: const Text("Démarrer l'intervention"))
              : FilledButton.icon(
                  style: i.statut == 'En cours' ? FilledButton.styleFrom(backgroundColor: Kgd.green) : null,
                  onPressed: widget.onOpen,
                  icon: Icon(i.statut == 'En cours' ? Icons.check_circle_outline : Icons.open_in_new),
                  label: Text(i.statut == 'En cours' ? 'Ouvrir pour terminer' : 'Ouvrir la fiche'),
                ),
        ),
      ]),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.i, required this.onTap, this.showDate = false});
  final InterventionItem i;
  final VoidCallback onTap;
  final bool showDate;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Panel(
      accent: i.couleur,
      onTap: onTap,
      child: Row(children: [
        SizedBox(
          width: 60,
          child: Column(children: [
            Text(i.heure, style: serif(19, weight: FontWeight.w800)),
            Text(i.fin, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(i.clientComplet, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            Text(showDate ? '${fmtDateMedium(i.date)} · ${i.service}' : i.service, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
            if (i.satisfaction != null) Padding(padding: const EdgeInsets.only(top: 4), child: Stars(i.satisfaction!, size: 15)),
          ]),
        ),
        StatusChip(i.statut),
      ]),
    );
  }
}

// ── À venir / Historique ────────────────────────────────────────────────────
class _UpcomingTab extends StatelessWidget {
  const _UpcomingTab({required this.items, required this.actions, required this.onOpen});
  final List<InterventionItem> items;
  final List<Widget> actions;
  final void Function(InterventionItem) onOpen;

  @override
  Widget build(BuildContext context) {
    final days = <String>[];
    for (final i in items) {
      if (!days.contains(i.date)) days.add(i.date);
    }
    return ListView(padding: EdgeInsets.zero, children: [
      HeroHeader(compact: true, eyebrow: 'Planning', title: 'À venir', actions: actions),
      PageBody(
        maxWidth: 640,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
          child: items.isEmpty
              ? const Padding(padding: EdgeInsets.only(top: 40), child: EmptyState(icon: Icons.event_available_outlined, title: 'Aucune intervention à venir'))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final d in days) ...[
                    SectionTitle(fmtDateLong(d)),
                    for (final i in items.where((x) => x.date == d)) Padding(padding: const EdgeInsets.only(bottom: 10), child: _Tile(i: i, onTap: () => onOpen(i))),
                  ],
                ]),
        ),
      ),
    ]);
  }
}

class _HistoryTab extends StatelessWidget {
  const _HistoryTab({required this.items, required this.actions, required this.onOpen});
  final List<InterventionItem> items;
  final List<Widget> actions;
  final void Function(InterventionItem) onOpen;

  @override
  Widget build(BuildContext context) => ListView(padding: EdgeInsets.zero, children: [
        HeroHeader(compact: true, eyebrow: '30 derniers jours', title: 'Historique', actions: actions),
        PageBody(
          maxWidth: 640,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
            child: items.isEmpty
                ? const Padding(padding: EdgeInsets.only(top: 40), child: EmptyState(icon: Icons.history, title: 'Aucune intervention terminée récemment'))
                : Column(children: [for (final i in items) Padding(padding: const EdgeInsets.only(bottom: 10), child: _Tile(i: i, onTap: () => onOpen(i), showDate: true))]),
          ),
        ),
      ]);
}

// ── Détail ──────────────────────────────────────────────────────────────────
class EmployeeInterventionScreen extends StatelessWidget {
  const EmployeeInterventionScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final api = context.read<ApiClient>();
    return Scaffold(
      appBar: null,
      body: AsyncView<InterventionItem>(
        load: () async => InterventionItem.fromJson(await api.get('/interventions/$id') as Json),
        builder: (context, i, reload) => _Detail(i: i, reload: reload),
      ),
    );
  }
}

class _Detail extends StatefulWidget {
  const _Detail({required this.i, required this.reload});
  final InterventionItem i;
  final Future<void> Function() reload;
  @override
  State<_Detail> createState() => _DetailState();
}

class _DetailState extends State<_Detail> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && widget.i.statut == 'En cours') setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  InterventionItem get i => widget.i;

  String? get _elapsed {
    if (i.statut != 'En cours' || i.debutReel == null) return null;
    final p = i.debutReel!.split(':').map(int.parse).toList();
    final now = DateTime.now();
    final mins = (now.hour * 60 + now.minute) - (p[0] * 60 + p[1]);
    return mins < 0 ? null : fmtHours(mins / 60);
  }

  Future<void> _action(String path, String ok, {Map<String, dynamic>? body}) async {
    try {
      await context.read<ApiClient>().post('/interventions/${i.id}/$path', body ?? const {});
      if (mounted) showOk(context, ok);
      await widget.reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _finish() async {
    final yes = await confirmDialog(context, title: "Terminer l'intervention ?", message: "L'heure de fin sera enregistrée maintenant.", confirmLabel: 'Terminer');
    if (!yes || !mounted) return;
    final obs = await promptText(context, title: 'Observation (facultatif)', label: 'Un problème, un oubli, un message pour la direction…', confirmLabel: 'Envoyer', minLength: 0);
    if (!mounted) return;
    await _action('terminer', 'Intervention terminée. Merci !', body: {if (obs != null && obs.isNotEmpty) 'observation': obs});
  }

  Future<void> _observe() async {
    final txt = await promptText(context, title: 'Ajouter une observation', label: 'Observation', minLength: 3);
    if (txt == null || !mounted) return;
    try {
      await context.read<ApiClient>().post('/interventions/${i.id}/notes', {'type': 'Observation', 'contenu': txt});
      await widget.reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Widget? _bottomBar(bool isToday) {
    Widget? button;
    if (i.statut == 'Confirmée') {
      button = FilledButton.icon(
        onPressed: isToday ? () => _action('demarrer', 'Intervention démarrée.') : null,
        icon: const Icon(Icons.play_arrow_rounded),
        label: Text(isToday ? "Démarrer l'intervention" : 'Démarrage possible le jour prévu'),
      );
    } else if (i.statut == 'En cours') {
      button = FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: Kgd.green),
        onPressed: _finish,
        icon: const Icon(Icons.check_circle_outline),
        label: const Text("Terminer l'intervention"),
      );
    }
    if (button == null) return null;
    return Container(
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, boxShadow: [BoxShadow(color: tint(Kgd.navy, 0.12), blurRadius: 20)]),
      child: SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), child: SizedBox(width: double.infinity, child: button))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isToday = i.date == isoDate(DateTime.now());
    final elapsed = _elapsed;
    return Scaffold(
      bottomNavigationBar: _bottomBar(isToday),
      body: RefreshIndicator(
        onRefresh: widget.reload,
        child: ListView(padding: EdgeInsets.zero, children: [
          HeroHeader(
            compact: true,
            eyebrow: fmtDateLong(i.date),
            title: i.service,
            subtitle: '${i.heure} – ${i.fin}  ·  ${fmtHours(i.duree)}',
            actions: [HeroAction(icon: Icons.close, tooltip: 'Fermer', onPressed: () => Navigator.pop(context))],
            child: Row(children: [
              StatusChip(i.statut),
              if (elapsed != null) ...[const SizedBox(width: 12), Text('En cours depuis $elapsed', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))],
            ]),
          ),
          PageBody(
            maxWidth: 640,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  if (i.clientTelephone != null) ...[
                    Expanded(child: FilledButton.tonalIcon(onPressed: () => _openUrl('tel:${i.clientTelephone}'), icon: const Icon(Icons.phone_outlined), label: const Text('Appeler'))),
                    const SizedBox(width: 10),
                  ],
                  Expanded(child: FilledButton.tonalIcon(onPressed: () => _openUrl(_mapsUrl(i.adresse)), icon: const Icon(Icons.directions_outlined), label: const Text('Itinéraire'))),
                ]),
                const SizedBox(height: 16),
                Panel(
                  accent: i.couleur,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    InfoRow(Icons.person_outline, 'Client', i.clientComplet),
                    if (i.clientTelephone != null) InfoRow(Icons.phone_outlined, 'Téléphone', i.clientTelephone!),
                    InfoRow(Icons.place_outlined, 'Adresse', i.adresse),
                    if (i.employes.length > 1) InfoRow(Icons.groups_outlined, 'Équipe', i.employes.map((e) => e.nomComplet).join(', ')),
                    Padding(padding: const EdgeInsets.only(top: 6), child: CollectionTag(i.collection, i.couleur)),
                  ]),
                ),
                if ((i.consignes ?? '').isNotEmpty || (i.clientInstructions ?? '').isNotEmpty) ...[
                  const SectionTitle('Consignes'),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: tint(const Color(0xFFF59E0B), 0.13), borderRadius: BorderRadius.circular(18), border: Border.all(color: tint(const Color(0xFFF59E0B), 0.4))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if ((i.consignes ?? '').isNotEmpty) Text(i.consignes!, style: const TextStyle(fontSize: 15, height: 1.4)),
                      if ((i.clientInstructions ?? '').isNotEmpty) Padding(padding: EdgeInsets.only(top: (i.consignes ?? '').isNotEmpty ? 8 : 0), child: Text('Accès : ${i.clientInstructions}', style: const TextStyle(height: 1.4))),
                    ]),
                  ),
                ],
                if (i.debutReel != null || i.finReel != null) ...[
                  const SectionTitle('Déroulement'),
                  Panel(
                    child: Column(children: [
                      if (i.debutReel != null) InfoRow(Icons.play_circle_outline, 'Début', i.debutReel!),
                      if (i.finReel != null) InfoRow(Icons.stop_circle_outlined, 'Fin', i.finReel!),
                    ]),
                  ),
                ],
                if (i.statut == 'À confirmer')
                  Padding(padding: const EdgeInsets.only(top: 16), child: Text('En attente de confirmation par la direction.', style: TextStyle(color: cs.onSurfaceVariant))),
                if (i.statut != 'Annulée') ...[
                  const SizedBox(height: 16),
                  OutlinedButton.icon(onPressed: _observe, icon: const Icon(Icons.edit_note), label: const Text('Ajouter une observation')),
                ],
                if (i.notes.isNotEmpty) ...[
                  const SectionTitle('Observations'),
                  for (final n in i.notes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Panel(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(n.contenu),
                          const SizedBox(height: 4),
                          Text('${n.auteur} · ${n.date}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                        ]),
                      ),
                    ),
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
