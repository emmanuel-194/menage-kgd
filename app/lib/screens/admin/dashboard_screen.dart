import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import 'intervention_detail_screen.dart';

class _DashData {
  _DashData(this.stats, this.today);
  final Json stats;
  final List<InterventionItem> today;
}

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.onNavigate});
  final ValueChanged<int> onNavigate;

  Future<_DashData> _load(ApiClient api) async {
    final stats = await api.get('/dashboard') as Json;
    final list = await api.get('/interventions', query: {'from': stats['date'] as String, 'to': stats['date'] as String}) as List;
    final today = list.cast<Json>().map(InterventionItem.fromJson).where((i) => i.statut != 'Annulée').toList();
    return _DashData(stats, today);
  }

  @override
  Widget build(BuildContext context) {
    final api = context.read<ApiClient>();
    final user = context.read<Session>().user!;
    return AsyncView<_DashData>(
      load: () => _load(api),
      builder: (context, data, reload) {
        final s = data.stats;
        final dem = (s['demandes'] as Map).cast<String, dynamic>();
        final inter = (s['interventions'] as Map).cast<String, dynamic>();
        final sat = (s['satisfaction'] as Map).cast<String, dynamic>();
        final emp = (s['employes'] as Map).cast<String, dynamic>();
        final cols = (s['parCollection'] as List).cast<Json>();
        final maxN = cols.fold<int>(1, (m, c) => (c['interventions30j'] as num).toInt() > m ? (c['interventions30j'] as num).toInt() : m);

        final tiles = <Widget>[
          StatTile(label: 'Demandes à traiter', value: '${dem['Reçue']}', icon: Icons.inbox, color: statusColor('Reçue'), onTap: () => onNavigate(1)),
          StatTile(label: 'Propositions en attente', value: '${dem['Proposée']}', icon: Icons.hourglass_top, color: statusColor('Proposée'), onTap: () => onNavigate(1)),
          StatTile(label: "Interventions aujourd'hui", value: '${inter['aujourdhui']}', icon: Icons.today, color: Kgd.blue, onTap: () => onNavigate(2)),
          StatTile(label: 'En retard', value: '${inter['enRetard']}', icon: Icons.warning_amber_rounded, color: (inter['enRetard'] as num) > 0 ? const Color(0xFFDC2626) : const Color(0xFF64748B), onTap: () => onNavigate(2)),
          StatTile(label: 'À confirmer', value: '${inter['aConfirmer']}', icon: Icons.pending_actions, color: statusColor('À confirmer'), onTap: () => onNavigate(2)),
          StatTile(label: 'Réalisées (30 jours)', value: '${inter['realisees30j']}', icon: Icons.task_alt, color: Kgd.green),
          StatTile(label: 'Satisfaction moyenne', value: sat['moyenne'] == null ? '—' : '${sat['moyenne']} / 5', icon: Icons.star_rounded, color: const Color(0xFFF59E0B)),
          StatTile(label: 'Employés actifs', value: '${emp['actifs']}${(emp['indisponibles'] as num) > 0 ? '  (+${emp['indisponibles']} indisp.)' : ''}', icon: Icons.badge, color: const Color(0xFF7C3AED), onTap: () => onNavigate(4)),
        ];

        return RefreshIndicator(
          onRefresh: reload,
          child: PageBody(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
              _Banner(
                name: user.nomComplet.split(' ').first,
                date: fmtDateLong(s['date'] as String),
                toConfirm: (dem['Reçue'] as num).toInt(),
                today: (inter['aujourdhui'] as num).toInt(),
                overdue: (inter['enRetard'] as num).toInt(),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(builder: (context, c) {
                final cols = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 560 ? 2 : 1);
                const gap = 12.0;
                final w = (c.maxWidth - gap * (cols - 1)) / cols;
                return Wrap(spacing: gap, runSpacing: gap, children: [for (final t in tiles) SizedBox(width: w, child: t)]);
              }),
              LayoutBuilder(builder: (context, c) {
                final two = c.maxWidth >= 800;
                final left = _TodayPanel(items: data.today, onChanged: reload);
                final right = _CollectionPanel(cols: cols, maxN: maxN, demandes: dem);
                if (two) {
                  return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: left), const SizedBox(width: 16), Expanded(child: right)]);
                }
                return Column(children: [left, right]);
              }),
            ]),
          ),
        );
      },
    );
  }
}

class _TodayPanel extends StatelessWidget {
  const _TodayPanel({required this.items, required this.onChanged});
  final List<InterventionItem> items;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SectionTitle("Aujourd'hui"),
        if (items.isEmpty)
          const Panel(child: Padding(padding: EdgeInsets.all(8), child: Text("Aucune intervention prévue aujourd'hui.")))
        else
          for (final i in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                accent: i.couleur,
                onTap: () async {
                  await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => InterventionDetailScreen(id: i.id)));
                  await onChanged();
                },
                child: Row(children: [
                  SizedBox(
                    width: 58,
                    child: Column(children: [
                      Text(i.heure, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      Text(i.fin, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    ]),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(i.clientComplet, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('${i.service} · ${i.employes.map((e) => e.prenom).join(', ')}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    ]),
                  ),
                  StatusChip(i.statut),
                ]),
              ),
            ),
      ]);
}

class _CollectionPanel extends StatelessWidget {
  const _CollectionPanel({required this.cols, required this.maxN, required this.demandes});
  final List<Json> cols;
  final int maxN;
  final Map<String, dynamic> demandes;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = demandes.values.fold<int>(0, (a, b) => a + (b as num).toInt());
    const order = ['Reçue', 'Proposée', 'Acceptée', 'Refusée', 'Rejetée'];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionTitle('Activité par collection (30 jours)'),
      Panel(
        child: Column(children: [
          for (final c in cols)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                SizedBox(width: 86, child: Text(c['nom'] as String, style: const TextStyle(fontWeight: FontWeight.w600))),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      minHeight: 14,
                      value: (c['interventions30j'] as num) / maxN,
                      backgroundColor: cs.surfaceContainerHighest,
                      valueColor: AlwaysStoppedAnimation(hexColor(c['couleur'] as String)),
                    ),
                  ),
                ),
                SizedBox(width: 74, child: Text('${c['interventions30j']}${c['noteMoyenne'] != null ? ' · ${c['noteMoyenne']}★' : ''}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600))),
              ]),
            ),
        ]),
      ),
      const SectionTitle('Demandes par statut'),
      Panel(
        child: Column(children: [
          if (total > 0)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 14,
                child: Row(children: [
                  for (final s in order)
                    if ((demandes[s] as num) > 0) Expanded(flex: (demandes[s] as num).toInt(), child: Container(color: statusColor(s))),
                ]),
              ),
            ),
          const SizedBox(height: 12),
          Wrap(spacing: 16, runSpacing: 8, children: [
            for (final s in order)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: statusColor(s), shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Text('$s : ${demandes[s]}'),
              ]),
          ]),
        ]),
      ),
    ]);
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.name, required this.date, required this.toConfirm, required this.today, required this.overdue});
  final String name, date;
  final int toConfirm, today, overdue;

  @override
  Widget build(BuildContext context) {
    final summary = <String>[
      if (toConfirm > 0) '$toConfirm demande${toConfirm > 1 ? 's' : ''} à traiter',
      if (today > 0) '$today intervention${today > 1 ? 's' : ''} aujourd\'hui',
      if (overdue > 0) '$overdue en retard',
    ];
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Kgd.navy, Kgd.navy2, Color(0xFF123F7A)])),
        child: CustomPaint(
          painter: DiamondPainter(tint(Colors.white, 0.07)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(date.toUpperCase(), style: TextStyle(color: tint(Colors.white, 0.65), fontSize: 12, letterSpacing: 1.6, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text('Bonjour $name', style: serif(30, color: Colors.white)),
              const SizedBox(height: 6),
              Text(summary.isEmpty ? 'Tout est à jour. Belle journée !' : summary.join('  ·  '), style: TextStyle(color: tint(Colors.white, 0.85), fontSize: 15)),
            ]),
          ),
        ),
      ),
    );
  }
}
