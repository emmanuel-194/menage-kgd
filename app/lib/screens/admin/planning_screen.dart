import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import 'intervention_detail_screen.dart';
import 'intervention_form_screen.dart';

class _PlanData {
  _PlanData(this.items, this.employees);
  final List<InterventionItem> items;
  final List<EmployeeItem> employees;
}

class PlanningScreen extends StatefulWidget {
  const PlanningScreen({super.key});
  @override
  State<PlanningScreen> createState() => _PlanningScreenState();
}

class _PlanningScreenState extends State<PlanningScreen> {
  DateTime _monday = mondayOf(DateTime.now());
  String? _emp;
  int _version = 0;

  Future<_PlanData> _load(ApiClient api) async {
    final sunday = _monday.add(const Duration(days: 6));
    final q = {'from': isoDate(_monday), 'to': isoDate(sunday), if (_emp != null) 'idEmp': _emp!};
    final items = (await api.get('/interventions', query: q) as List).cast<Json>().map(InterventionItem.fromJson).toList();
    final emps = (await api.get('/employes') as List).cast<Json>().map(EmployeeItem.fromJson).toList();
    return _PlanData(items, emps);
  }

  void _shift(int weeks) => setState(() {
        _monday = _monday.add(Duration(days: 7 * weeks));
        _version++;
      });

  Future<void> _open(BuildContext context, InterventionItem i) async {
    await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => InterventionDetailScreen(id: i.id)));
    if (mounted) setState(() => _version++);
  }

  Future<void> _planNew(BuildContext context) async {
    final api = context.read<ApiClient>();
    try {
      final list = (await api.get('/demandes', query: {'statut': 'Acceptée'}) as List).cast<Json>().map(DemandeItem.fromJson).toList();
      if (!context.mounted) return;
      if (list.isEmpty) {
        showOk(context, 'Aucune demande acceptée à planifier.');
        return;
      }
      final chosen = await showFormDialog<DemandeItem>(
        context,
        title: 'Planifier quelle demande ?',
        builder: (ctx) => ListView(shrinkWrap: true, children: [
          for (final d in list)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${d.ref} · ${d.clientComplet}'),
              subtitle: Text([d.frequence, if (d.collection != null) d.collection!].join(' · ')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(ctx, d),
            ),
        ]),
      );
      if (chosen != null && context.mounted) {
        await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => InterventionFormScreen(demande: chosen)));
        if (mounted) setState(() => _version++);
      }
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = context.read<ApiClient>();
    final end = _monday.add(const Duration(days: 6));
    final label = '${fmtDateMedium(isoDate(_monday))} – ${fmtDateMedium(isoDate(end))}';
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _planNew(context), icon: const Icon(Icons.add), label: const Text('Planifier')),
      body: AsyncView<_PlanData>(
        key: ValueKey('${isoDate(_monday)}|$_emp|$_version'),
        load: () => _load(api),
        builder: (context, data, reload) => Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              IconButton.outlined(tooltip: 'Semaine précédente', onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left)),
              Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              IconButton.outlined(tooltip: 'Semaine suivante', onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right)),
              TextButton(onPressed: () => setState(() { _monday = mondayOf(DateTime.now()); _version++; }), child: const Text("Aujourd'hui")),
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<String?>(
                  initialValue: _emp,
                  isExpanded: true,
                  decoration: deco(context, 'Employé'),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('Tous les employés')),
                    for (final e in data.employees) DropdownMenuItem<String?>(value: e.id, child: Text(e.nomComplet, overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (v) => setState(() { _emp = v; _version++; }),
                ),
              ),
            ]),
          ),
          Expanded(child: _Week(monday: _monday, items: data.items, onOpen: (i) => _open(context, i), onRefresh: reload)),
        ]),
      ),
    );
  }
}

class _Week extends StatelessWidget {
  const _Week({required this.monday, required this.items, required this.onOpen, required this.onRefresh});
  final DateTime monday;
  final List<InterventionItem> items;
  final void Function(InterventionItem) onOpen;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final days = [for (var i = 0; i < 7; i++) monday.add(Duration(days: i))];
    final todayIso = isoDate(DateTime.now());
    List<InterventionItem> of(DateTime d) => items.where((i) => i.date == isoDate(d)).toList();
    final wide = MediaQuery.of(context).size.width >= 1100;
    final cs = Theme.of(context).colorScheme;

    if (wide) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final d in days)
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                constraints: const BoxConstraints(minHeight: 420),
                decoration: BoxDecoration(
                  color: isoDate(d) == todayIso ? tint(cs.primary, 0.06) : cs.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: isoDate(d) == todayIso ? cs.primary : cs.outlineVariant),
                ),
                padding: const EdgeInsets.all(8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                    child: Text(fmtDateMedium(isoDate(d)), style: TextStyle(fontWeight: FontWeight.w800, color: isoDate(d) == todayIso ? cs.primary : null)),
                  ),
                  for (final i in of(d)) Padding(padding: const EdgeInsets.only(bottom: 6), child: _Card(i: i, onTap: () => onOpen(i), compact: true)),
                ]),
              ),
            ),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: PageBody(
        maxWidth: 760,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 96), children: [
          for (final d in days) ...[
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 8),
              child: Text(fmtDay(d), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: isoDate(d) == todayIso ? cs.primary : null)),
            ),
            if (of(d).isEmpty) Text('Rien de prévu', style: TextStyle(color: cs.onSurfaceVariant)),
            for (final i in of(d)) Padding(padding: const EdgeInsets.only(bottom: 8), child: _Card(i: i, onTap: () => onOpen(i))),
          ],
        ]),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.i, required this.onTap, this.compact = false});
  final InterventionItem i;
  final VoidCallback onTap;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cancelled = i.statut == 'Annulée';
    final subtle = TextStyle(fontSize: 12, color: cs.onSurfaceVariant);
    return Opacity(
      opacity: cancelled ? 0.55 : 1,
      child: Panel(
        accent: i.couleur,
        padding: EdgeInsets.all(compact ? 8 : 12),
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${i.heure} – ${i.fin}', style: const TextStyle(fontWeight: FontWeight.w800))),
            Container(width: 10, height: 10, decoration: BoxDecoration(color: statusColor(i.statut), shape: BoxShape.circle)),
          ]),
          const SizedBox(height: 2),
          Text(i.clientComplet, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(i.service, maxLines: 1, overflow: TextOverflow.ellipsis, style: subtle),
          Text(i.employes.map((e) => e.prenom).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: subtle),
          if (!compact) ...[const SizedBox(height: 6), Align(alignment: Alignment.centerLeft, child: StatusChip(i.statut))],
        ]),
      ),
    );
  }
}
