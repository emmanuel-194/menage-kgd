import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/session.dart';
import '../../core/theme.dart';
import 'catalogue_screen.dart';
import 'clients_screen.dart';
import 'dashboard_screen.dart';
import 'demandes_screen.dart';
import 'employes_screen.dart';
import 'planning_screen.dart';

class _Dest {
  const _Dest(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon, selectedIcon;
}

const _dests = [
  _Dest('Tableau de bord', Icons.space_dashboard_outlined, Icons.space_dashboard),
  _Dest('Demandes', Icons.inbox_outlined, Icons.inbox),
  _Dest('Planning', Icons.calendar_month_outlined, Icons.calendar_month),
  _Dest('Clients', Icons.people_outline, Icons.people),
  _Dest('Employés', Icons.badge_outlined, Icons.badge),
  _Dest('Catalogue', Icons.diamond_outlined, Icons.diamond),
];

/// Espace Direction : navigation latérale sur grand écran, tiroir sur petit écran.
class AdminShell extends StatefulWidget {
  const AdminShell({super.key});
  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;

  void _go(int i) => setState(() => _index = i);

  Widget _page() {
    switch (_index) {
      case 0:
        return DashboardScreen(onNavigate: _go);
      case 1:
        return const DemandesScreen();
      case 2:
        return const PlanningScreen();
      case 3:
        return const ClientsScreen();
      case 4:
        return const EmployesScreen();
      default:
        return const CatalogueScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 900;
    final session = context.watch<Session>();
    final title = _dests[_index].label;

    if (wide) {
      return Scaffold(
        body: Row(children: [
          _Rail(index: _index, onSelect: _go, name: session.user?.nomComplet ?? '', onLogout: session.logout),
          Expanded(
            child: Scaffold(
              appBar: AppBar(title: Text(title)),
              body: _page(),
            ),
          ),
        ]),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      drawer: Drawer(
        child: SafeArea(
          child: Column(children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
              decoration: const BoxDecoration(gradient: LinearGradient(colors: [Kgd.navy, Kgd.navy2])),
              child: Row(children: [
                Image.asset('assets/mark.png', height: 52),
                const SizedBox(width: 12),
                Text('Ménage KGD', style: serif(20, color: Colors.white)),
              ]),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < _dests.length; i++)
              ListTile(
                leading: Icon(i == _index ? _dests[i].selectedIcon : _dests[i].icon),
                title: Text(_dests[i].label),
                selected: i == _index,
                onTap: () {
                  Navigator.pop(context);
                  _go(i);
                },
              ),
            const Spacer(),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout),
              title: Text(session.user?.nomComplet ?? 'Déconnexion'),
              subtitle: const Text('Se déconnecter'),
              onTap: session.logout,
            ),
          ]),
        ),
      ),
      body: _page(),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.index, required this.onSelect, required this.name, required this.onLogout});
  final int index;
  final ValueChanged<int> onSelect;
  final String name;
  final Future<void> Function() onLogout;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 264,
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Kgd.navy, Color(0xFF0A2347)])),
      child: SafeArea(
        child: Column(children: [
          const SizedBox(height: 24),
          Image.asset('assets/mark.png', height: 76),
          const SizedBox(height: 8),
          Text('Ménage KGD', style: serif(21, color: Colors.white)),
          const SizedBox(height: 2),
          Text('ESPACE DIRECTION', style: TextStyle(color: tint(Colors.white, 0.55), fontSize: 11, letterSpacing: 1.8, fontWeight: FontWeight.w600)),
          const SizedBox(height: 28),
          for (var i = 0; i < _dests.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: Material(
                color: i == index ? tint(Colors.white, 0.12) : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onSelect(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                    child: Row(children: [
                      Container(width: 3, height: 20, decoration: BoxDecoration(color: i == index ? Kgd.green : Colors.transparent, borderRadius: BorderRadius.circular(3))),
                      const SizedBox(width: 11),
                      Icon(i == index ? _dests[i].selectedIcon : _dests[i].icon, size: 22, color: i == index ? Colors.white : tint(Colors.white, 0.65)),
                      const SizedBox(width: 12),
                      Text(_dests[i].label, style: TextStyle(color: i == index ? Colors.white : tint(Colors.white, 0.72), fontWeight: i == index ? FontWeight.w700 : FontWeight.w500)),
                    ]),
                  ),
                ),
              ),
            ),
          const Spacer(),
          Container(
            margin: const EdgeInsets.all(14),
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            decoration: BoxDecoration(color: tint(Colors.white, 0.08), borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              CircleAvatar(radius: 18, backgroundColor: Kgd.green, child: Text(name.isEmpty ? '?' : name[0].toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
              const SizedBox(width: 10),
              Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
              IconButton(tooltip: 'Se déconnecter', icon: Icon(Icons.logout, color: tint(Colors.white, 0.8)), onPressed: onLogout),
            ]),
          ),
        ]),
      ),
    );
  }
}
