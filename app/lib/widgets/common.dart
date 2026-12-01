import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/theme.dart';

// ── Couleurs de statut ──────────────────────────────────────────────────────
Color statusColor(String s) {
  switch (s) {
    case 'Reçue':
      return const Color(0xFF2563EB);
    case 'Proposée':
    case 'À confirmer':
    case 'En congé':
      return const Color(0xFFD97706);
    case 'Acceptée':
    case 'Terminée':
    case 'Actif':
      return const Color(0xFF16A34A);
    case 'Confirmée':
      return const Color(0xFF0891B2);
    case 'En cours':
      return const Color(0xFF7C3AED);
    case 'Rejetée':
      return const Color(0xFFDC2626);
    default: // Refusée, Annulée, Inactif, Absent
      return const Color(0xFF64748B);
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key});
  final String label;
  @override
  Widget build(BuildContext context) {
    final c = statusColor(label);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: tint(c, 0.14), borderRadius: BorderRadius.circular(999)),
      child: Text(label, style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

class CollectionTag extends StatelessWidget {
  const CollectionTag(this.name, this.color, {super.key});
  final String name;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
      ]);
}

// ── Mise en page ────────────────────────────────────────────────────────────
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.child, this.maxWidth = 1100});
  final Widget child;
  final double maxWidth;
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.accent});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? accent;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final r = BorderRadius.circular(18);
    Widget content = Padding(padding: padding, child: child);
    if (accent != null) {
      content = IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(width: 5, color: accent),
          Expanded(child: content),
        ]),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: r,
        border: Border.all(color: cs.outlineVariant),
        boxShadow: dark ? null : [BoxShadow(color: tint(Kgd.navy, 0.06), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: Material(color: Colors.transparent, child: InkWell(onTap: onTap, child: content)),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 10),
        child: Row(children: [
          Expanded(child: Text(text, style: serif(19))),
          if (trailing != null) trailing!,
        ]),
      );
}

class InfoRow extends StatelessWidget {
  const InfoRow(this.icon, this.label, this.value, {super.key, this.onTap});
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 20, color: cs.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              Text(value, style: TextStyle(fontSize: 15, color: onTap != null ? cs.primary : null, fontWeight: FontWeight.w500)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, required this.icon, required this.color, this.onTap});
  final String label, value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Panel(
      onTap: onTap,
      child: Row(children: [
        Container(
          width: 46, height: 46,
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [tint(color, 0.22), tint(color, 0.08)]),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: color),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: serif(26, weight: FontWeight.w800, height: 1.1)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
          ]),
        ),
      ]),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.subtitle});
  final IconData icon;
  final String title;
  final String? subtitle;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 48, color: cs.outline),
          const SizedBox(height: 12),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle!, textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
          ],
        ]),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.error, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.cloud_off_rounded, size: 48, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 12),
            Text(errorMessage(error), textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Réessayer')),
            ],
          ]),
        ),
      );
}

String errorMessage(Object e) => e is ApiException ? e.message : (e is String ? e : 'Une erreur inattendue est survenue.');

// ── Chargement asynchrone ───────────────────────────────────────────────────
class AsyncView<T> extends StatefulWidget {
  const AsyncView({super.key, required this.load, required this.builder});
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;
  @override
  State<AsyncView<T>> createState() => _AsyncViewState<T>();
}

class _AsyncViewState<T> extends State<AsyncView<T>> {
  late Future<T> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.load();
  }

  Future<void> _reload() async {
    final f = widget.load();
    setState(() => _future = f);
    try {
      await f;
    } catch (_) {/* l'erreur est affichée par le FutureBuilder */}
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) return ErrorState(error: snap.error!, onRetry: _reload);
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          return widget.builder(context, snap.data as T, _reload);
        },
      );
}

// ── Messages et dialogues ───────────────────────────────────────────────────
void showError(BuildContext context, Object e) {
  final lines = e is ApiException ? e.detailLines : const <String>[];
  final msg = lines.isEmpty ? errorMessage(e) : '${errorMessage(e)}\n${lines.join('\n')}';
  final cs = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), backgroundColor: cs.error, behavior: SnackBarBehavior.floating));
}

void showOk(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));
}

Future<bool> confirmDialog(BuildContext context, {required String title, required String message, String confirmLabel = 'Confirmer', bool destructive = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Retour')),
        FilledButton(
          style: destructive ? FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error) : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return r == true;
}

/// Demande un texte à l'utilisateur (motif de rejet, observation…).
Future<String?> promptText(BuildContext context, {required String title, required String label, String confirmLabel = 'Enregistrer', int minLength = 1, int maxLength = 255}) async {
  final ctrl = TextEditingController();
  final key = GlobalKey<FormState>();
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Form(
        key: key,
        child: SizedBox(
          width: 420,
          child: TextFormField(
            controller: ctrl,
            autofocus: true,
            maxLines: 3,
            maxLength: maxLength,
            decoration: deco(ctx, label),
            validator: (v) => (v == null || v.trim().length < minLength) ? 'Minimum $minLength caractères.' : null,
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
        FilledButton(
          onPressed: () {
            if (key.currentState!.validate()) Navigator.pop(ctx, ctrl.text.trim());
          },
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  ctrl.dispose();
  return r;
}

// ── Champs ──────────────────────────────────────────────────────────────────
class PickerField extends StatelessWidget {
  const PickerField({super.key, required this.label, required this.value, required this.icon, required this.onTap});
  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: InputDecorator(
          decoration: deco(context, label, icon: icon),
          child: Text(value, style: const TextStyle(fontSize: 16)),
        ),
      );
}

class Stars extends StatelessWidget {
  const Stars(this.value, {super.key, this.size = 18});
  final int value;
  final double size;
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(
          5,
          (i) => Icon(i < value ? Icons.star_rounded : Icons.star_outline_rounded, size: size, color: const Color(0xFFF59E0B)),
        ),
      );
}

class StarPicker extends StatelessWidget {
  const StarPicker({super.key, required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(
          5,
          (i) => IconButton(
            iconSize: 38,
            tooltip: '${i + 1} sur 5',
            onPressed: () => onChanged(i + 1),
            icon: Icon(i < value ? Icons.star_rounded : Icons.star_outline_rounded, color: const Color(0xFFF59E0B)),
          ),
        ),
      );
}

/// Pastille avec les initiales d'une personne.
class Avatar extends StatelessWidget {
  const Avatar(this.text, {super.key, this.color, this.radius = 18});
  final String text;
  final Color? color;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return CircleAvatar(
      radius: radius,
      backgroundColor: tint(c, 0.16),
      child: Text(text, style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: radius * 0.75)),
    );
  }
}

/// Boîte de dialogue de formulaire : largeur bornée et défilement si l'écran est petit.
Future<T?> showFormDialog<T>(BuildContext context, {required String title, required Widget Function(BuildContext) builder}) =>
    showDialog<T>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 700),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: serif(22)),
              const SizedBox(height: 16),
              Flexible(child: builder(ctx)),
            ]),
          ),
        ),
      ),
    );


// ── Éléments de marque ──────────────────────────────────────────────────────

/// Losanges en filigrane (clin d'œil au logo et à l'univers joaillerie).
class DiamondPainter extends CustomPainter {
  const DiamondPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    void diamond(double cx, double cy, double r) {
      final path = Path()
        ..moveTo(cx, cy - r)
        ..lineTo(cx + r, cy)
        ..lineTo(cx, cy + r)
        ..lineTo(cx - r, cy)
        ..close();
      canvas.drawPath(path, p);
      canvas.drawLine(Offset(cx - r, cy), Offset(cx + r, cy), p);
      canvas.drawLine(Offset(cx, cy - r), Offset(cx - r * 0.35, cy), p);
      canvas.drawLine(Offset(cx, cy - r), Offset(cx + r * 0.35, cy), p);
    }

    diamond(size.width - 40, 20, 90);
    diamond(size.width - 150, size.height - 10, 55);
    diamond(size.width * 0.55, 6, 28);
  }

  @override
  bool shouldRepaint(covariant DiamondPainter old) => old.color != color;
}

/// Bandeau d'en-tête bleu marine avec dégradé et filigrane, utilisé en haut des écrans client, employé et direction.
class HeroHeader extends StatelessWidget {
  const HeroHeader({super.key, required this.title, this.eyebrow, this.subtitle, this.actions = const [], this.child, this.compact = false});
  final String title;
  final String? eyebrow;
  final String? subtitle;
  final List<Widget> actions;
  final Widget? child;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Kgd.navy, Kgd.navy2, Color(0xFF123F7A)]),
        borderRadius: BorderRadius.only(bottomLeft: Radius.circular(30), bottomRight: Radius.circular(30)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(30), bottomRight: Radius.circular(30)),
        child: CustomPaint(
          painter: DiamondPainter(tint(Colors.white, 0.07)),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 14, 12, compact ? 20 : 28),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Image.asset('assets/mark.png', height: 34),
                  const SizedBox(width: 10),
                  Expanded(child: Text('Ménage KGD', style: serif(17, color: Colors.white))),
                  ...actions,
                ]),
                SizedBox(height: compact ? 14 : 22),
                if (eyebrow != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 8, bottom: 4),
                    child: Text(eyebrow!.toUpperCase(), style: TextStyle(color: tint(Colors.white, 0.65), fontSize: 12, letterSpacing: 1.6, fontWeight: FontWeight.w600)),
                  ),
                Padding(padding: const EdgeInsets.only(right: 8), child: Text(title, style: serif(compact ? 26 : 32, color: Colors.white, height: 1.15))),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8, right: 8),
                    child: Text(subtitle!, style: TextStyle(color: tint(Colors.white, 0.8), fontSize: 14.5, height: 1.4)),
                  ),
                if (child != null) ...[const SizedBox(height: 18), child!],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Icône d'action claire pour les en-têtes sombres.
class HeroAction extends StatelessWidget {
  const HeroAction({super.key, required this.icon, required this.tooltip, required this.onPressed});
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => IconButton(tooltip: tooltip, onPressed: onPressed, icon: Icon(icon, color: Colors.white));
}

/// Bloc date « jour / mois » coloré.
class DateBlock extends StatelessWidget {
  const DateBlock({super.key, required this.day, required this.month, required this.color, this.size = 62});
  final String day, month;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tint(color, 0.20), tint(color, 0.08)]),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(month.toUpperCase(), style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
          Text(day, style: serif(size * 0.42, color: color, height: 1.1)),
        ]),
      );
}

/// Progression d'une demande : Reçue → Proposée → Acceptée (ou issue négative).
class StatusSteps extends StatelessWidget {
  const StatusSteps(this.statut, {super.key});
  final String statut;
  static const _steps = ['Reçue', 'Proposée', 'Acceptée'];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (statut == 'Rejetée' || statut == 'Refusée') {
      return Row(children: [
        Icon(statut == 'Rejetée' ? Icons.block : Icons.cancel_outlined, size: 18, color: statusColor(statut)),
        const SizedBox(width: 6),
        Text(statut == 'Rejetée' ? 'Demande non retenue' : 'Proposition refusée', style: TextStyle(color: statusColor(statut), fontWeight: FontWeight.w700)),
      ]);
    }
    final current = _steps.indexOf(statut);
    return Row(children: [
      for (var i = 0; i < _steps.length; i++) ...[
        Column(children: [
          Container(
            width: 22, height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i <= current ? Kgd.green : Colors.transparent,
              border: Border.all(color: i <= current ? Kgd.green : cs.outlineVariant, width: 2),
            ),
            child: i <= current ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
          ),
          const SizedBox(height: 4),
          Text(_steps[i], style: TextStyle(fontSize: 11, fontWeight: i == current ? FontWeight.w800 : FontWeight.w500, color: i <= current ? null : cs.onSurfaceVariant)),
        ]),
        if (i < _steps.length - 1)
          Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 18), child: Container(height: 2, color: i < current ? Kgd.green : cs.outlineVariant))),
      ],
    ]);
  }
}
