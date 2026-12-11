import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/look.dart';
import '../core/session.dart';
import 'attendance.dart';
import 'banners.dart';
import 'bills.dart';
import 'billing.dart';
import 'categories.dart';
import 'customers.dart';
import 'dashboard.dart';
import 'notifications.dart';
import 'offers.dart';
import 'orders.dart';
import 'products.dart';
import 'profile.dart';
import 'roster.dart';
import 'salary.dart';
import 'sales.dart';
import 'settings.dart';
import 'staff.dart';

enum Access { team, manager, admin }

enum Section {
  home('Home', Icons.home_outlined, Icons.home_rounded),
  billing('New bill', Icons.add_box_outlined, Icons.add_box_rounded),
  bills('Bills', Icons.receipt_long_outlined),
  products('Products', Icons.grid_view_outlined, Icons.grid_view_rounded),
  categories('Categories', Icons.category_outlined),
  offers('Offers', Icons.local_offer_outlined),
  banners('Banners', Icons.view_carousel_outlined),
  roster('Roster', Icons.calendar_month_outlined),
  attendance('Attendance', Icons.schedule_rounded),
  sales('Sales', Icons.bar_chart_rounded, null, Access.manager),
  salary('Salary', Icons.payments_outlined, null, Access.admin),
  orders('Online orders', Icons.local_shipping_outlined, null, Access.admin),
  customers('Customers', Icons.people_alt_outlined, null, Access.admin),
  notifications('Notifications', Icons.campaign_outlined, null, Access.admin),
  staff('Staff', Icons.badge_outlined, null, Access.admin),
  settings('Settings', Icons.settings_outlined);

  const Section(
    this.label,
    this.icon, [
    this.selectedIcon,
    this.access = Access.team,
  ]);
  final String label;
  final IconData icon;
  final IconData? selectedIcon;
  final Access access;

  bool allows(Session s) => switch (access) {
    Access.team => true,
    Access.manager => s.isManager,
    Access.admin => s.isAdmin,
  };
}

class Shell extends StatefulWidget {
  const Shell({super.key, required this.session});
  final Session session;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final _scaffold = GlobalKey<ScaffoldState>();

  /// Sections opened so far, newest last; the back button walks it.
  final _history = <Section>[Section.home];
  final _visited = <Section>{Section.home};

  Session get _session => widget.session;
  Section get _current => _history.last;
  late final List<Section> _sections =
      Section.values.where((s) => s.allows(_session)).toList();

  void _go(Section s) => setState(() {
    if (s == Section.home) {
      _history.removeRange(1, _history.length);
    } else if (s != _current) {
      _history
        ..remove(s)
        ..add(s);
    }
    _visited.add(s);
  });

  void _back() => setState(_history.removeLast);

  Widget _page(Section s) => switch (s) {
    Section.home => DashboardPage(session: _session, onNavigate: _go),
    Section.billing => BillingPage(session: _session),
    Section.bills => BillsPage(session: _session),
    Section.products => ProductsPage(session: _session),
    Section.categories => CategoriesPage(session: _session),
    Section.offers => OffersPage(session: _session),
    Section.banners => const BannersPage(),
    Section.attendance => AttendancePage(session: _session),
    Section.orders => const OrdersPage(),
    Section.roster => RosterPage(session: _session),
    Section.sales => const SalesPage(),
    Section.salary => SalaryPage(session: _session),
    Section.customers => const CustomersPage(),
    Section.notifications => const NotificationsPage(),
    Section.staff => StaffPage(session: _session),
    Section.settings => SettingsPage(session: _session),
  };

  Widget _menu({required bool inDrawer}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final groups = <String, List<Section>>{};
    for (final s in _sections) {
      groups.putIfAbsent(s == Section.home ? '' : s.look.group, () => []).add(s);
    }
    Widget item(Section s) {
      final selected = s == _current;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: Material(
          color: selected ? tint(context, s.color) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () {
              if (inDrawer) Navigator.pop(context);
              _go(s);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: selected ? s.color : tint(context, s.color),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(selected ? s.selectedIcon ?? s.icon : s.icon,
                      size: 17, color: selected ? Colors.white : s.color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(s.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 14,
                          color: selected ? scheme.onSurface : null,
                          fontWeight: selected ? FontWeight.w800 : FontWeight.w500)),
                ),
              ]),
            ),
          ),
        ),
      );
    }

    return Material(
      color: scheme.surface,
      child: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
            child: Row(children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [Color(0xFF0A84E0), Color(0xFF1B2559)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.storefront_rounded, color: Colors.white, size: 21),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Ecom Store',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  Text('Admin panel',
                      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                ]),
              ),
            ]),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(10, 4, 10, 10), children: [
              for (final g in groups.entries) ...[
                if (g.key.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
                    child: Text(g.key.toUpperCase(),
                        style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurfaceVariant)),
                  ),
                for (final s in g.value) item(s),
              ],
            ]),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(children: [
              StreamBuilder<User?>(
                stream: FirebaseAuth.instance.userChanges(),
                initialData: _session.user,
                builder: (context, user) =>
                    Avatar(name: _session.name, photo: user.data?.photoURL, radius: 17),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_session.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(
                      switch (_session.role) {
                        Role.superAdmin => 'Super admin',
                        Role.manager => 'Store manager',
                        _ => 'Employee',
                      },
                      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    const tabs = [Section.home, Section.products, Section.billing, Section.roster];
    final tab = tabs.indexOf(_current);
    // Pages are built on first visit and kept, so an unfinished bill or a
    // scroll position survives switching sections.
    final body = IndexedStack(
      index: _sections.indexOf(_current),
      children: [
        for (final s in _sections)
          _visited.contains(s)
              ? TickerMode(enabled: s == _current, child: _page(s))
              : const SizedBox.shrink()
      ],
    );
    final scaffold = Scaffold(
      key: _scaffold,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: _history.length > 1
            ? IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                onPressed: _back)
            : wide
                ? null
                : IconButton(
                    tooltip: 'Menu',
                    icon: const Icon(Icons.menu_rounded),
                    onPressed: () => _scaffold.currentState?.openDrawer()),
        title: Text(_current == Section.home ? (wide ? 'Dashboard' : 'Ecom Store') : _current.label),
        actions: [
          IconButton(
            tooltip: 'Profile',
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                    builder: (_) => ProfilePage(session: _session))),
            icon: StreamBuilder<User?>(
              stream: FirebaseAuth.instance.userChanges(),
              initialData: _session.user,
              builder: (context, user) => Avatar(
                  name: _session.name, photo: user.data?.photoURL, radius: 15),
            ),
          ),
          const SizedBox(width: 4),
        ],
        shape: Border(
            bottom: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
      ),
      drawer: wide ? null : Drawer(child: _menu(inDrawer: true)),
      body: body,
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: tab < 0 ? tabs.length : tab,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
              onDestinationSelected: (i) =>
                  i < tabs.length ? _go(tabs[i]) : _scaffold.currentState?.openDrawer(),
              destinations: [
                for (final s in tabs)
                  NavigationDestination(
                      icon: Icon(s.icon),
                      selectedIcon: Icon(s.selectedIcon ?? s.icon),
                      label: s.label),
                const NavigationDestination(icon: Icon(Icons.menu_rounded), label: 'More'),
              ],
            ),
    );
    final page = wide
        ? Row(children: [
            SizedBox(width: 248, child: _menu(inDrawer: false)),
            const VerticalDivider(width: 1),
            Expanded(child: scaffold),
          ])
        : scaffold;
    // Android's back gesture walks the same history as the button.
    return PopScope(
      canPop: _history.length == 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: page,
    );
  }
}
