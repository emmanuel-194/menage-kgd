import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import 'intervention_form_screen.dart';

/// Détail d'une intervention côté direction : statut, équipe, notes, historique.
class InterventionDetailScreen extends StatelessWidget {
  const InterventionDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final api = context.read<ApiClient>();
    return Scaffold(
      appBar: AppBar(title: const Text('Intervention')),
      body: AsyncView<InterventionItem>(
        load: () async => InterventionItem.fromJson(await api.get('/interventions/$id') as Json),
        builder: (context, i, reload) => RefreshIndicator(onRefresh: reload, child: PageBody(maxWidth: 820, child: _Body(i: i, reload: reload))),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.i, required this.reload});
  final InterventionItem i;
  final Future<void> Function() reload;

  Future<void> _status(BuildContext context, String statut) async {
    final cancel = statut == 'Annulée';
    final yes = await confirmDialog(
      context,
      title: cancel ? "Annuler l'intervention ?" : "Confirmer l'intervention ?",
      message: cancel ? 'Le rendez-vous associé sera annulé également.' : 'Le rendez-vous sera marqué comme confirmé.',
      confirmLabel: cancel ? "Annuler l'intervention" : 'Confirmer',
      destructive: cancel,
    );
    if (!yes || !context.mounted) return;
    try {
      await context.read<ApiClient>().post('/interventions/${i.id}/statut', {'statut': statut});
      await reload();
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Future<void> _edit(BuildContext context) async {
    await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => InterventionFormScreen(existing: i)));
    await reload();
  }

  Future<void> _note(BuildContext context) async {
    final r = await showFormDialog<Json>(context, title: 'Ajouter une note', builder: (_) => const _NoteForm());
    if (r == null || !context.mounted) return;
    try {
      await context.read<ApiClient>().post('/interventions/${i.id}/notes', r);
      await reload();
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Future<void> _call(String phone) async {
    try {
      await launchUrl(Uri(scheme: 'tel', path: phone));
    } catch (_) {/* pas de téléphonie sur cet appareil */}
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 48), children: [
      Row(children: [
        StatusChip(i.statut),
        const SizedBox(width: 10),
        CollectionTag(i.collection, i.couleur),
      ]),
      const SizedBox(height: 12),
      Panel(
        accent: i.couleur,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(i.service, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          InfoRow(Icons.event, 'Date', '${fmtDateLong(i.date)} · ${i.heure} – ${i.fin} (${fmtHours(i.duree)})'),
          InfoRow(Icons.person_outline, 'Client', '${i.clientComplet}  ·  ${i.refDem}'),
          if (i.clientTelephone != null) InfoRow(Icons.phone_outlined, 'Téléphone', i.clientTelephone!, onTap: () => _call(i.clientTelephone!)),
          InfoRow(Icons.place_outlined, 'Adresse du service', i.adresse),
          if (i.consignes != null && i.consignes!.isNotEmpty) InfoRow(Icons.sticky_note_2_outlined, 'Consignes', i.consignes!),
          if (i.debutReel != null) InfoRow(Icons.play_circle_outline, 'Début réel', i.debutReel!),
          if (i.finReel != null) InfoRow(Icons.stop_circle_outlined, 'Fin réelle', i.finReel!),
          if (i.satisfaction != null)
            Padding(padding: const EdgeInsets.only(top: 6), child: Row(children: [const Text('Satisfaction : '), Stars(i.satisfaction!)])),
        ]),
      ),
      const SectionTitle('Équipe'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final e in i.employes)
          Chip(avatar: Avatar(initials(e.prenom, e.nom), radius: 12), label: Text(e.nomComplet)),
        if (i.employes.isEmpty) const Text('Aucun employé affecté.'),
      ]),
      const SectionTitle('Actions'),
      Wrap(spacing: 10, runSpacing: 10, children: [
        if (i.statut == 'À confirmer') FilledButton.icon(onPressed: () => _status(context, 'Confirmée'), icon: const Icon(Icons.check), label: const Text('Confirmer')),
        if (i.modifiable) OutlinedButton.icon(onPressed: () => _edit(context), icon: const Icon(Icons.edit_calendar_outlined), label: const Text('Modifier / replanifier')),
        if (i.modifiable)
          OutlinedButton.icon(
            onPressed: () => _status(context, 'Annulée'),
            style: OutlinedButton.styleFrom(foregroundColor: cs.error),
            icon: const Icon(Icons.event_busy),
            label: const Text('Annuler'),
          ),
        OutlinedButton.icon(onPressed: () => _note(context), icon: const Icon(Icons.note_add_outlined), label: const Text('Ajouter une note')),
      ]),
      if (i.notes.isNotEmpty) ...[
        const SectionTitle('Notes'),
        for (final n in i.notes)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(n.type, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Text('${n.auteur} · ${n.date}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                ]),
                const SizedBox(height: 4),
                if (n.note != null) Stars(n.note!),
                Text(n.contenu),
              ]),
            ),
          ),
      ],
      if (i.historique.isNotEmpty) ...[
        const SectionTitle('Historique des statuts'),
        Panel(
          child: Column(children: [
            for (final h in i.historique)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Icon(Icons.history, size: 18, color: cs.onSurfaceVariant),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${h['ancien'] ?? 'Création'} → ${h['nouveau']}')),
                  Text('${h['auteur']} · ${h['date']}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                ]),
              ),
          ]),
        ),
      ],
    ]);
  }
}

class _NoteForm extends StatefulWidget {
  const _NoteForm();
  @override
  State<_NoteForm> createState() => _NoteFormState();
}

class _NoteFormState extends State<_NoteForm> {
  final _key = GlobalKey<FormState>();
  final _text = TextEditingController();
  String _type = 'Note interne';
  int _stars = 0;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _go() {
    if (_type == 'Satisfaction' && _stars == 0) {
      showError(context, 'Choisissez une note de 1 à 5.');
      return;
    }
    if (_type != 'Satisfaction' && !_key.currentState!.validate()) return;
    Navigator.pop<Json>(context, {
      'type': _type,
      'contenu': _text.text.trim(),
      if (_type == 'Satisfaction') 'note': _stars,
    });
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _key,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: deco(context, 'Type de note'),
              items: const [
                DropdownMenuItem(value: 'Note interne', child: Text('Note interne (direction)')),
                DropdownMenuItem(value: 'Observation', child: Text('Observation sur le déroulement')),
                DropdownMenuItem(value: 'Satisfaction', child: Text('Satisfaction du client (après appel)')),
              ],
              onChanged: (v) => setState(() => _type = v ?? _type),
            ),
            const SizedBox(height: 12),
            if (_type == 'Satisfaction') StarPicker(value: _stars, onChanged: (v) => setState(() => _stars = v)),
            TextFormField(
              controller: _text,
              maxLines: 3,
              maxLength: 255,
              decoration: deco(context, _type == 'Satisfaction' ? 'Commentaire (facultatif)' : 'Contenu'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Écrivez la note.' : null,
            ),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
              const SizedBox(width: 8),
              FilledButton(onPressed: _go, child: const Text('Enregistrer')),
            ]),
          ]),
        ),
      );
}
