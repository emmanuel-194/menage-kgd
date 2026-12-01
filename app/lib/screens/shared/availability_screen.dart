import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';

/// Disponibilités d'un employé : déclarées par lui-même, consultables et modifiables par la direction.
class AvailabilityScreen extends StatefulWidget {
  const AvailabilityScreen({super.key, required this.employeId, this.title = 'Mes disponibilités'});
  final String employeId;
  final String title;
  @override
  State<AvailabilityScreen> createState() => _AvailabilityScreenState();
}

class _AvailabilityScreenState extends State<AvailabilityScreen> {
  int _version = 0;

  Future<void> _add(BuildContext context) async {
    final ok = await showFormDialog<bool>(context, title: 'Ajouter une disponibilité', builder: (_) => _AddForm(employeId: widget.employeId));
    if (ok == true) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    final api = context.read<ApiClient>();
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _add(context), icon: const Icon(Icons.add), label: const Text('Ajouter')),
      body: AsyncView<List<Disponibilite>>(
        key: ValueKey(_version),
        load: () async => (await api.get('/employes/${widget.employeId}/disponibilites', query: {'from': isoDate(DateTime.now())}) as List).cast<Json>().map(Disponibilite.fromJson).toList(),
        builder: (context, list, reload) {
          if (list.isEmpty) {
            return const EmptyState(icon: Icons.event_available_outlined, title: 'Aucune disponibilité à venir', subtitle: 'Sans disponibilité déclarée un jour donné, aucune restriction n\'est appliquée à la planification.');
          }
          return PageBody(
            maxWidth: 640,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final d = list[i];
                return Panel(
                  child: Row(children: [
                    const Icon(Icons.event_available, color: Kgd.green),
                    const SizedBox(width: 12),
                    Expanded(child: Text('${fmtDateLong(d.jour)}\n${d.debut} – ${d.fin}', style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4))),
                    IconButton(
                      tooltip: 'Supprimer',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        try {
                          await api.delete('/employes/${widget.employeId}/disponibilites/${d.id}');
                          await reload();
                        } catch (e) {
                          if (context.mounted) showError(context, e);
                        }
                      },
                    ),
                  ]),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _AddForm extends StatefulWidget {
  const _AddForm({required this.employeId});
  final String employeId;
  @override
  State<_AddForm> createState() => _AddFormState();
}

class _AddFormState extends State<_AddForm> {
  DateTime _day = DateTime.now();
  TimeOfDay _from = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _to = const TimeOfDay(hour: 17, minute: 0);
  bool _busy = false;

  Future<TimeOfDay?> _time(TimeOfDay init) => showTimePicker(
        context: context,
        initialTime: init,
        builder: (ctx, child) => MediaQuery(data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true), child: child!),
      );

  Future<void> _save() async {
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    try {
      await context.read<ApiClient>().post('/employes/${widget.employeId}/disponibilites', {
        'jour': isoDate(_day),
        'debut': fmtTimeOfDay(_from.hour, _from.minute),
        'fin': fmtTimeOfDay(_to.hour, _to.minute),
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
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PickerField(
          label: 'Jour',
          value: fmtDateLong(isoDate(_day)),
          icon: Icons.event,
          onTap: () async {
            final now = DateTime.now();
            final d = await showDatePicker(context: context, initialDate: _day, firstDate: DateTime(now.year, now.month, now.day), lastDate: DateTime(now.year + 1));
            if (d != null) setState(() => _day = d);
          },
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: PickerField(label: 'De', value: fmtTimeOfDay(_from.hour, _from.minute), icon: Icons.schedule, onTap: () async { final t = await _time(_from); if (t != null) setState(() => _from = t); })),
          const SizedBox(width: 12),
          Expanded(child: PickerField(label: 'À', value: fmtTimeOfDay(_to.hour, _to.minute), icon: Icons.schedule, onTap: () async { final t = await _time(_to); if (t != null) setState(() => _to = t); })),
        ]),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Annuler')),
          const SizedBox(width: 8),
          FilledButton(onPressed: _busy ? null : _save, child: const Text('Ajouter')),
        ]),
      ]);
}
