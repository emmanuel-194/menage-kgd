import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hide = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<Session>().login(_email.text, _password.text);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 900;
    final form = _buildForm(context);
    if (wide) {
      return Scaffold(
        body: Row(children: [
          Expanded(flex: 11, child: _brandPanel(context)),
          Expanded(
            flex: 9,
            child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(48), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: form))),
          ),
        ]),
      );
    }
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(children: [
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Kgd.navy, Kgd.navy2, Color(0xFF123F7A)]),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
              child: CustomPaint(
                painter: DiamondPainter(tint(Colors.white, 0.07)),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 28, 24, 36),
                    child: Column(children: [
                      Image.asset('assets/mark.png', height: 92),
                      const SizedBox(height: 10),
                      Text('Ménage KGD', style: serif(30, color: Colors.white)),
                      const SizedBox(height: 6),
                      Text('De catastrophique à éclatant.', style: TextStyle(color: tint(Colors.white, 0.8), fontSize: 14)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: form),
          ),
        ]),
      ),
    );
  }

  Widget _brandPanel(BuildContext context) => Container(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Kgd.navy, Kgd.navy2, Color(0xFF123F7A)])),
        child: CustomPaint(
          painter: DiamondPainter(tint(Colors.white, 0.06)),
          child: Padding(
            padding: const EdgeInsets.all(56),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Image.asset('assets/mark.png', height: 130),
              const SizedBox(height: 28),
              Text('Ménage KGD', style: serif(44, color: Colors.white)),
              const SizedBox(height: 14),
              Text('De catastrophique à éclatant, avec constance et rigueur.', style: serif(20, weight: FontWeight.w400, color: tint(Colors.white, 0.9), height: 1.35)),
              const SizedBox(height: 28),
              Text('Demandes, planning et suivi des prestations d\'entretien, au même endroit.', style: TextStyle(color: tint(Colors.white, 0.7), fontSize: 15, height: 1.5)),
              const SizedBox(height: 32),
              Row(children: [
                for (final c in const [Color(0xFF10B981), Color(0xFFE11D48), Color(0xFF93C5FD), Color(0xFF3B5BDB), Color(0xFFF1F5F9)])
                  Container(margin: const EdgeInsets.only(right: 10), width: 14, height: 14, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
              ]),
            ]),
          ),
        ),
      );

  Widget _buildForm(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Connexion', style: serif(30)),
        const SizedBox(height: 4),
        Text('Accédez à votre espace.', style: TextStyle(color: cs.onSurfaceVariant)),
        const SizedBox(height: 24),
        TextFormField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.username],
          textInputAction: TextInputAction.next,
          decoration: deco(context, 'Courriel', icon: Icons.mail_outline),
          validator: (v) => (v == null || !v.contains('@')) ? 'Entrez un courriel valide.' : null,
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _password,
          obscureText: _hide,
          autofillHints: const [AutofillHints.password],
          onFieldSubmitted: (_) => _submit(),
          decoration: deco(context, 'Mot de passe', icon: Icons.lock_outline).copyWith(
            suffixIcon: IconButton(
              tooltip: _hide ? 'Afficher' : 'Masquer',
              icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
              onPressed: () => setState(() => _hide = !_hide),
            ),
          ),
          validator: (v) => (v == null || v.isEmpty) ? 'Entrez votre mot de passe.' : null,
        ),
        if (_error != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: tint(cs.error, 0.1), borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              Icon(Icons.error_outline, color: cs.error, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(_error!, style: TextStyle(color: cs.error))),
            ]),
          ),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2.5)) : const Text('Se connecter'),
        ),
        const SizedBox(height: 8),
        TextButton(onPressed: _busy ? null : () => _register(context), child: const Text('Nouveau client ? Créer un compte')),
      ]),
    );
  }

  Future<void> _register(BuildContext context) async {
    await showFormDialog<void>(context, title: 'Créer un compte client', builder: (_) => const _RegisterForm());
  }
}

class _RegisterForm extends StatefulWidget {
  const _RegisterForm();
  @override
  State<_RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<_RegisterForm> {
  final _key = GlobalKey<FormState>();
  final _c = {for (final k in ['prenom', 'nom', 'telephone', 'adresse', 'email', 'motDePasse']) k: TextEditingController()};
  String _type = 'Résidentiel';
  bool _busy = false;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  String? _req(String? v) => (v == null || v.trim().isEmpty) ? 'Champ obligatoire.' : null;

  Future<void> _go() async {
    if (!_key.currentState!.validate()) return;
    setState(() => _busy = true);
    final session = context.read<Session>();
    final nav = Navigator.of(context);
    try {
      await session.register({
        'prenom': _c['prenom']!.text.trim(),
        'nom': _c['nom']!.text.trim(),
        'telephone': _c['telephone']!.text.trim(),
        'adresse': _c['adresse']!.text.trim(),
        'email': _c['email']!.text.trim(),
        'motDePasse': _c['motDePasse']!.text,
        'type': _type,
      });
      nav.pop();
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
            Row(children: [
              Expanded(child: TextFormField(controller: _c['prenom'], decoration: deco(context, 'Prénom'), validator: _req)),
              const SizedBox(width: 12),
              Expanded(child: TextFormField(controller: _c['nom'], decoration: deco(context, 'Nom'), validator: _req)),
            ]),
            const SizedBox(height: 12),
            TextFormField(controller: _c['telephone'], keyboardType: TextInputType.phone, decoration: deco(context, 'Téléphone', icon: Icons.phone_outlined), validator: (v) => (v == null || v.trim().length < 6) ? 'Numéro invalide.' : null),
            const SizedBox(height: 12),
            TextFormField(controller: _c['adresse'], decoration: deco(context, 'Adresse du service', icon: Icons.home_outlined), validator: (v) => (v == null || v.trim().length < 5) ? 'Adresse trop courte.' : null),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: deco(context, 'Type de client'),
              items: const [DropdownMenuItem(value: 'Résidentiel', child: Text('Particulier (résidentiel)')), DropdownMenuItem(value: 'Commercial', child: Text('Commerce ou entreprise'))],
              onChanged: (v) => setState(() => _type = v ?? 'Résidentiel'),
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _c['email'], keyboardType: TextInputType.emailAddress, decoration: deco(context, 'Courriel', icon: Icons.mail_outline), validator: (v) => (v == null || !v.contains('@')) ? 'Courriel invalide.' : null),
            const SizedBox(height: 12),
            TextFormField(controller: _c['motDePasse'], obscureText: true, decoration: deco(context, 'Mot de passe (8 caractères min.)', icon: Icons.lock_outline), validator: (v) => (v == null || v.length < 8) ? '8 caractères minimum.' : null),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Annuler')),
              const SizedBox(width: 8),
              FilledButton(onPressed: _busy ? null : _go, child: const Text('Créer mon compte')),
            ]),
          ]),
        ),
      );
}
