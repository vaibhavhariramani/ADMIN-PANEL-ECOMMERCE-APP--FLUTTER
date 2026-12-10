import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';

import 'data/data_provider.dart';
import 'firebase_options.dart';
import 'screens/banners.dart';
import 'screens/billing.dart';
import 'screens/category.dart';
import 'screens/dashboard.dart';
import 'screens/employees.dart';
import 'screens/login.dart';
import 'screens/new_employee.dart';
import 'screens/new_product.dart';
import 'screens/orders.dart';
import 'screens/products.dart';
import 'screens/receipt.dart';
import 'screens/regions.dart';
import 'screens/users.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!AppFirebaseOptions.isConfigured) {
    runApp(const _MissingConfigApp());
    return;
  }
  await Firebase.initializeApp(options: AppFirebaseOptions.web);
  if (AppFirebaseOptions.useEmulator) {
    FirebaseFirestore.instance.useFirestoreEmulator('localhost', 8080);
    await FirebaseAuth.instance.useAuthEmulator('localhost', 9099);
    await FirebaseStorage.instance.useStorageEmulator('localhost', 9199);
  }
  runApp(const EcomAdminApp());
}

const _brandColor = Color(0xff172B4D);

class EcomAdminApp extends StatelessWidget {
  const EcomAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ecom Admin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.blue,
        scaffoldBackgroundColor: const Color(0xffeef1f5),
        cardTheme: const CardThemeData(elevation: 0),
      ),
      home: const AuthGate(),
    );
  }
}

/// Shows the login screen until a user who is listed in `Admins` signs in.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final user = snap.data;
        if (user == null) return const LoginScreen();
        return FutureBuilder<bool>(
          future: dataProvider
              .col(Collections.admins)
              .doc(user.uid)
              .get()
              .then((d) => d.exists)
              .catchError((_) => false),
          builder: (context, admin) {
            if (!admin.hasData) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            if (!admin.data!) {
              FirebaseAuth.instance.signOut();
              return const LoginScreen(
                message: 'This account is not an admin of this store.',
              );
            }
            return AdminShell(email: user.email ?? '');
          },
        );
      },
    );
  }
}

class _NavItem {
  const _NavItem(this.label, this.icon, {this.group});
  final String label;
  final IconData icon;
  final String? group;
}

const _nav = [
  _NavItem('Dashboard', Icons.dashboard_outlined),
  _NavItem('Regions', Icons.location_on_outlined, group: 'Store'),
  _NavItem('Banners', Icons.image_outlined),
  _NavItem('Customers', Icons.person_outline),
  _NavItem('Categories', Icons.category_outlined),
  _NavItem('New product', Icons.add_business_outlined, group: 'Products'),
  _NavItem('All products', Icons.inventory_2_outlined),
  _NavItem('In progress', Icons.shopping_bag_outlined, group: 'Orders'),
  _NavItem('Completed', Icons.check_circle_outline),
  _NavItem('Cancelled', Icons.cancel_outlined),
  _NavItem('New delivery partner', Icons.person_add_alt_1, group: 'Delivery'),
  _NavItem('Delivery partners', Icons.delivery_dining),
  _NavItem('New bill', Icons.point_of_sale, group: 'Counter'),
  _NavItem('Counter sales', Icons.receipt_long_outlined),
];

class AdminShell extends StatefulWidget {
  const AdminShell({super.key, required this.email});
  final String email;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;

  Widget _page(int i) => switch (i) {
    0 => DashboardScreen(onOpen: (i) => setState(() => _index = i)),
    1 => const RegionsScreen(),
    2 => const BannersScreen(),
    3 => const UsersScreen(),
    4 => const CategoryScreen(),
    5 => const NewProductScreen(),
    6 => const ProductsScreen(),
    7 => const OrdersScreen(key: ValueKey('active'), view: OrdersView.active),
    8 => const OrdersScreen(
      key: ValueKey('completed'),
      view: OrdersView.completed,
    ),
    9 => const OrdersScreen(
      key: ValueKey('cancelled'),
      view: OrdersView.cancelled,
    ),
    10 => const NewEmployeeScreen(),
    12 => const BillingScreen(),
    13 => const SalesScreen(),
    _ => const EmployeesScreen(),
  };

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final sidebar = _Sidebar(
      selected: _index,
      email: widget.email,
      onSelect: (i) {
        setState(() => _index = i);
        if (!wide) Navigator.of(context).maybePop();
      },
    );
    return Scaffold(
      appBar: wide
          ? null
          : AppBar(
              backgroundColor: _brandColor,
              foregroundColor: Colors.white,
              title: Text(_nav[_index].label),
            ),
      drawer: wide ? null : Drawer(child: sidebar),
      body: Row(
        children: [
          if (wide) SizedBox(width: 250, child: sidebar),
          Expanded(child: _page(_index)),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.selected,
    required this.email,
    required this.onSelect,
  });
  final int selected;
  final String email;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    const muted = Color(0xffc4cad4);
    return Container(
      color: _brandColor,
      child: Column(
        children: [
          const ListTile(
            contentPadding: EdgeInsets.fromLTRB(20, 24, 20, 16),
            leading: Icon(Icons.storefront, color: Colors.white),
            title: Text(
              'Ecom Admin',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                for (var i = 0; i < _nav.length; i++) ...[
                  if (_nav[i].group != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                      child: Text(
                        _nav[i].group!.toUpperCase(),
                        style: const TextStyle(
                          color: muted,
                          fontSize: 12,
                          letterSpacing: 1,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ListTile(
                    dense: true,
                    selected: i == selected,
                    selectedTileColor: Colors.white.withValues(alpha: 0.12),
                    selectedColor: Colors.white,
                    iconColor: muted,
                    textColor: muted,
                    leading: Icon(_nav[i].icon),
                    title: Text(
                      _nav[i].label,
                      style: const TextStyle(fontSize: 14),
                    ),
                    onTap: () => onSelect(i),
                  ),
                ],
              ],
            ),
          ),
          const Divider(color: Colors.white24, height: 1),
          ListTile(
            iconColor: muted,
            textColor: muted,
            leading: const Icon(Icons.logout),
            title: Text(email, overflow: TextOverflow.ellipsis),
            subtitle: const Text('Sign out', style: TextStyle(color: muted)),
            onTap: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
    );
  }
}

class _MissingConfigApp extends StatelessWidget {
  const _MissingConfigApp();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Firebase is not configured.\n\n'
              'Copy firebase.env.example.json to firebase.env.json, fill in '
              'your web app config and run:\n'
              'flutter run -d chrome --dart-define-from-file=firebase.env.json\n\n'
              'Or try it locally with the emulator:\n'
              'flutter run -d chrome --dart-define=USE_FIREBASE_EMULATOR=true',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
