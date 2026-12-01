import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';

class _Refs {
  _Refs(this.collections, this.employees);
  final List<CollectionItem> collections;
  final List<EmployeeItem> employees;
}

/// Planification d'une intervention (nouvelle, à partir d'une demande acceptée) ou replanification (existante).
/// Les conflits d'horaire sont vérifiés en direct auprès de l'API avant l'enregistrement.
class InterventionFormScreen extends StatelessWidget {
  const InterventionFormScreen({super.key, this.demande, this.existing}) : assert(demande != null || existing != null);
  final DemandeItem? demande;
  final InterventionItem? existing;

  @override
  Widget build(BuildContext context) {
    final api = context.read<ApiClient>();
    return Scaffold(
      appBar: AppBar(title: Text(existing == null ? 'Planifier une intervention' : 'Modifier l\'intervention')),
      body: AsyncView<_Refs>(
        load: () async {
          final cols = (await api.get('/collections') as List).cast<Json>().map(CollectionItem.fromJson).toList();
          final emps = (await api.get('/employes') as List).cast<Json>().map(EmployeeItem.fromJson).toList();
          return _Refs(cols, emps);
        },
        builder: (context, refs, _) => PageBody(maxWidth: 760, child: _Form(refs: refs, demande: demande, existing: existing)),
      ),
    );
  }
}

class _Form extends StatefulWidget {
  const _Form({required this.refs, this.demande, this.existing});
  final _Refs refs;
  final DemandeItem? demande;
  final InterventionItem? existing;
  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  final _key = GlobalKey<FormState>();
  final _adresse = TextEditingController();
  final _consignes = TextEditingController();
  late DateTime _date;
  late TimeOfDay _time;
  double _duree = 3;
  String? _serviceId;
  final Set<String> _emps = {};
  Timer? _debounce;
  int _checkVersion = 0;
  List<String> _conflits = [];
  List<String> _avert = [];
  bool _checking = false;
  bool _busy = false;

  bool get _isEdit => widget.existing != null;

  List<ServiceItem> get _services {
    final cid = widget.demande?.collectionId;
    final all = [for (final c in widget.refs.collections) ...c.services];
    return cid == null ? all : all.where((s) => s.idCollect == cid).toList();
  }

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _date = parseIso(e.date);
      final p = e.heure.split(':').map(int.parse).toList();
      _time = TimeOfDay(hour: p[0], minute: p[1]);
      _duree = e.duree;
      _adresse.text = e.adresse;
      _consignes.text = e.consignes ?? '';
      _emps.addAll(e.employes.map((x) => x.id));
      _serviceId = e.serviceId;
    } else {
      _date = DateTime.now().add(const Duration(days: 1));
      _time = const TimeOfDay(hour: 9, minute: 0);
      _adresse.text = widget.demande?.clientAdresse ?? '';
      final s = _services;
      if (s.isNotEmpty) _serviceId = s.first.id;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _adresse.dispose();
    _consignes.dispose();
    super.dispose();
  }

  String get _heure => fmtTimeOfDay(_time.hour, _time.minute);

  Map<String, dynamic> get _slot => {
        'date': isoDate(_date),
        'heure': _heure,
        'duree': _duree,
        'employes': _emps.toList(),
      };

  void _scheduleCheck() {
    _debounce?.cancel();
    if (_emps.isEmpty) {
      setState(() {
        _conflits = [];
        _avert = [];
        _checking = false;
      });
      return;
    }
    setState(() => _checking = true);
    _debounce = Timer(const Duration(milliseconds: 350), _check);
  }

  Future<void> _check() async {
    final v = ++_checkVersion;
    try {
      final body = {..._slot, if (_isEdit) 'ignorerInter': widget.existing!.id};
      final r = await context.read<ApiClient>().post('/interventions/verifier-conflits', body) as Json;
      if (!mounted || v != _checkVersion) return;
      setState(() {
        _conflits = _messages(r['conflits']);
        _avert = _messages(r['avertissements']);
        _checking = false;
      });
    } catch (_) {
      if (mounted && v == _checkVersion) setState(() => _checking = false);
    }
  }

  List<String> _messages(dynamic l) => l is List ? l.map((e) => '${(e as Map)['message']}').toList() : <String>[];

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(now) && !_isEdit ? now : _date,
      firstDate: _isEdit ? DateTime(now.year - 1) : DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
    );
    if (d != null) {
      setState(() => _date = d);
      _scheduleCheck();
    }
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: _time, builder: (ctx, child) => MediaQuery(data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true), child: child!));
    if (t != null) {
      setState(() => _time = t);
      _scheduleCheck();
    }
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    if (_emps.isEmpty) {
      showError(context, 'Affectez au moins un employé.');
      return;
    }
    setState(() => _busy = true);
    final api = context.read<ApiClient>();
    final nav = Navigator.of(context);
    final body = {
      ..._slot,
      'adresse': _adresse.text.trim(),
      'consignes': _consignes.text.trim().isEmpty ? null : _consignes.text.trim(),
    };
    try {
      Json r;
      if (_isEdit) {
        r = await api.put('/interventions/${widget.existing!.id}', body) as Json;
      } else {
        r = await api.post('/interventions', {...body, 'refDem': widget.demande!.ref, 'idServ': _serviceId}) as Json;
      }
      final warn = _messages(r['avertissements']);
      nav.pop();
      if (warn.isNotEmpty && mounted) showOk(context, 'Enregistré. Attention : ${warn.join(' ')}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (e is ApiException && e.status == 409 && e.details is Map) {
        final d = e.details as Map;
        setState(() {
          _conflits = _messages(d['conflits']);
          _avert = _messages(d['avertissements']);
        });
      }
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final emps = [...widget.refs.employees]..sort((a, b) => a.actif == b.actif ? a.nom.compareTo(b.nom) : (a.actif ? -1 : 1));
    final d = widget.demande;
    return Form(
      key: _key,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 48), children: [
        if (d != null) Panel(child: Row(children: [const Icon(Icons.assignment_outlined), const SizedBox(width: 12), Expanded(child: Text('${d.ref} · ${d.clientComplet}', style: const TextStyle(fontWeight: FontWeight.w700)))])),
        if (widget.existing != null) Panel(child: Row(children: [const Icon(Icons.assignment_outlined), const SizedBox(width: 12), Expanded(child: Text('${widget.existing!.refDem} · ${widget.existing!.clientComplet} · ${widget.existing!.service}', style: const TextStyle(fontWeight: FontWeight.w700)))])),
        const SizedBox(height: 16),
        if (!_isEdit)
          DropdownButtonFormField<String>(
            initialValue: _serviceId,
            isExpanded: true,
            decoration: deco(context, 'Service', icon: Icons.cleaning_services_outlined),
            items: [for (final s in _services) DropdownMenuItem(value: s.id, child: Text(s.libelle))],
            onChanged: (v) => setState(() => _serviceId = v),
            validator: (v) => v == null ? 'Choisissez un service.' : null,
          ),
        if (!_isEdit) const SizedBox(height: 14),
        LayoutBuilder(builder: (context, c) {
          final fields = [
            PickerField(label: 'Date', value: fmtDateMedium(isoDate(_date)), icon: Icons.event, onTap: _pickDate),
            PickerField(label: 'Heure de début', value: _heure, icon: Icons.schedule, onTap: _pickTime),
            DropdownButtonFormField<double>(
              initialValue: _duree,
              decoration: deco(context, 'Durée', icon: Icons.timelapse),
              items: [for (var h = 1.0; h <= 10; h += 0.5) DropdownMenuItem(value: h, child: Text(fmtHours(h)))],
              onChanged: (v) {
                setState(() => _duree = v ?? _duree);
                _scheduleCheck();
              },
            ),
          ];
          if (c.maxWidth < 560) {
            return Column(children: [for (final f in fields) Padding(padding: const EdgeInsets.only(bottom: 14), child: f)]);
          }
          return Row(children: [for (var i = 0; i < fields.length; i++) ...[if (i > 0) const SizedBox(width: 12), Expanded(child: fields[i])]]);
        }),
        Text('Fin prévue : ${endTime(_heure, _duree)}', style: TextStyle(color: cs.onSurfaceVariant)),
        const SizedBox(height: 14),
        TextFormField(
          controller: _adresse,
          decoration: deco(context, 'Adresse du service', icon: Icons.place_outlined),
          validator: (v) => (v == null || v.trim().length < 5) ? 'Adresse trop courte.' : null,
        ),
        const SizedBox(height: 14),
        TextFormField(controller: _consignes, maxLength: 255, maxLines: 2, decoration: deco(context, 'Consignes pour l\'équipe (clé, code, animaux…)', icon: Icons.sticky_note_2_outlined)),
        const SectionTitle('Équipe affectée'),
        for (final e in emps)
          CheckboxListTile(
            value: _emps.contains(e.id),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(e.nomComplet, style: TextStyle(fontWeight: FontWeight.w600, color: e.actif ? null : cs.onSurfaceVariant)),
            subtitle: Text(e.service),
            secondary: e.actif ? CollectionTag(e.collection, e.couleur) : StatusChip(e.etat),
            onChanged: (v) {
              setState(() => v == true ? _emps.add(e.id) : _emps.remove(e.id));
              _scheduleCheck();
            },
          ),
        const SizedBox(height: 8),
        _ConflictBox(checking: _checking, conflits: _conflits, avert: _avert, hasEmployees: _emps.isNotEmpty),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: (_busy || _conflits.isNotEmpty) ? null : _save,
          icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_outlined),
          label: Text(_isEdit ? 'Enregistrer les modifications' : 'Planifier l\'intervention'),
        ),
      ]),
    );
  }
}

class _ConflictBox extends StatelessWidget {
  const _ConflictBox({required this.checking, required this.conflits, required this.avert, required this.hasEmployees});
  final bool checking, hasEmployees;
  final List<String> conflits, avert;

  Widget _row(IconData icon, Color color, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, size: 18, color: color), const SizedBox(width: 8), Expanded(child: Text(text))]),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const ok = Color(0xFF16A34A);
    const warn = Color(0xFFD97706);
    final Color border = conflits.isNotEmpty ? cs.error : (avert.isNotEmpty ? warn : (hasEmployees && !checking ? ok : cs.outlineVariant));
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: border), color: tint(border, 0.06)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!hasEmployees) _row(Icons.info_outline, cs.onSurfaceVariant, 'Choisissez au moins un employé : les conflits d\'horaire seront vérifiés automatiquement.'),
        if (hasEmployees && checking) _row(Icons.sync, cs.onSurfaceVariant, 'Vérification des disponibilités…'),
        for (final c in conflits) _row(Icons.error_outline, cs.error, c),
        for (final a in avert) _row(Icons.warning_amber_rounded, warn, a),
        if (hasEmployees && !checking && conflits.isEmpty && avert.isEmpty) _row(Icons.check_circle_outline, ok, 'Aucun conflit : le créneau est libre pour toute l\'équipe.'),
      ]),
    );
  }
}
