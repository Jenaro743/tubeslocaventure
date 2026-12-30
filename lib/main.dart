import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/local_store.dart';
import 'data/ticket_pdf.dart';
import 'data/wisata_seed_data.dart';
import 'models/wisata.dart';
import 'models/wisata_order.dart';

void main() => runApp(const LocaventureApp());

const _green = Color(0xFF1B5E20);
const _primary = Color(0xFF2E7D32);
const _mint = Color(0xFFE8F5E9);
const _gold = Color(0xFFD4AF37);
const _catalogSeedVersion = '3';
const _platform = MethodChannel('com.locaventure.cianjur/local');
const _orderWaitingAdmin = 'Menunggu konfirmasi admin';
const _orderWaitingPayment = 'Menunggu pembayaran';
const _orderWaitingVerification = 'Menunggu verifikasi pembayaran';
const _orderTicketIssued = 'Tiket diterbitkan';
const _orderRejected = 'Pesanan ditolak';

class LocaventureApp extends StatefulWidget {
  const LocaventureApp({super.key});

  @override
  State<LocaventureApp> createState() => _LocaventureAppState();
}

class _LocaventureAppState extends State<LocaventureApp> {
  final _store = LocalStore();
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _favorites = <String>{};
  final _history = <String>[];
  final _orders = <WisataOrder>[];
  List<Wisata> _items = List<Wisata>.from(wisataSeed);
  ThemeMode _themeMode = ThemeMode.light;
  String? _role;
  String _accountName = '';
  bool _ready = false;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _favorites.addAll(await _store.readIds('favorites'));
    _history.addAll(await _store.readIds('history'));
    final storedOrders = await _store.readString('orders');
    if (storedOrders != null && storedOrders.isNotEmpty) {
      final decodedOrders = jsonDecode(storedOrders) as List<dynamic>;
      _orders.addAll(
        decodedOrders.map(
          (order) => WisataOrder.fromJson(order as Map<String, dynamic>),
        ),
      );
    }
    final storedItems = await _store.readString('wisata');
    final catalogVersion = await _store.readString('catalogSeedVersion');
    if (storedItems != null && storedItems.isNotEmpty) {
      try {
        final decoded = jsonDecode(storedItems) as List<dynamic>;
        _items = decoded
            .map((value) => Wisata.fromJson(value as Map<String, dynamic>))
            .toList();
      } catch (_) {
        _items = List<Wisata>.from(wisataSeed);
      }
      if (catalogVersion != _catalogSeedVersion) {
        final seedIds = wisataSeed.map((item) => item.id).toSet();
        final customItems = _items
            .where((item) => !seedIds.contains(item.id))
            .toList();
        _items = [...wisataSeed, ...customItems];
        await _store.writeString(
          'wisata',
          jsonEncode(_items.map((item) => item.toJson()).toList()),
        );
      }
    }
    await _store.writeString('catalogSeedVersion', _catalogSeedVersion);
    final mode = await _store.readString('themeMode');
    _themeMode = switch (mode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.light,
    };
    _role = await _store.readString('role');
    _accountName = await _store.readString('accountName') ?? '';
    if (mounted) setState(() => _ready = true);
  }

  Future<void> _toggleFavorite(Wisata item) async {
    setState(() {
      if (!_favorites.add(item.id)) _favorites.remove(item.id);
    });
    await _store.writeIds('favorites', _favorites.toList());
  }

  Future<void> _openDetail(Wisata item) async {
    setState(() {
      _history.remove(item.id);
      _history.insert(0, item.id);
      if (_history.length > 12) _history.removeLast();
    });
    await _store.writeIds('history', _history);
    if (!mounted) return;
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => _DetailPage(
          item: item,
          isFavorite: _favorites.contains(item.id),
          onFavorite: () => _toggleFavorite(item),
          accountName: _accountName,
          isTraveler: _role == 'wisatawan',
          onBook: _addOrder,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _setTheme(ThemeMode mode) async {
    setState(() => _themeMode = mode);
    await _store.writeString('themeMode', mode.name);
  }

  Future<void> _saveItems() async {
    await _store.writeString(
      'wisata',
      jsonEncode(_items.map((item) => item.toJson()).toList()),
    );
  }

  Future<void> _addItem(Wisata item) async {
    setState(() => _items = [..._items, item]);
    await _saveItems();
  }

  Future<void> _updateItem(Wisata item) async {
    setState(() {
      _items = _items
          .map((existing) => existing.id == item.id ? item : existing)
          .toList();
    });
    await _saveItems();
  }

  Future<void> _deleteItem(Wisata item) async {
    setState(() {
      _items = _items.where((existing) => existing.id != item.id).toList();
      _favorites.remove(item.id);
      _history.remove(item.id);
    });
    await _saveItems();
    await _store.writeIds('favorites', _favorites.toList());
    await _store.writeIds('history', _history);
  }

  Future<void> _addOrder(WisataOrder order) async {
    setState(() => _orders.insert(0, order));
    await _saveOrders();
  }

  Future<void> _updateOrder(WisataOrder order) async {
    setState(() {
      final index = _orders.indexWhere((existing) => existing.id == order.id);
      if (index != -1) _orders[index] = order;
    });
    await _saveOrders();
  }

  Future<void> _saveOrders() async {
    await _store.writeString(
      'orders',
      jsonEncode(_orders.map((order) => order.toJson()).toList()),
    );
  }

  Future<void> _downloadTicket(WisataOrder order) async {
    if (!order.isPaid) {
      throw StateError('E-tiket hanya tersedia setelah pembayaran lunas.');
    }
    final bytes = await buildTicketPdf(order);
    final filename =
        'e-tiket-${order.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '-')}.pdf';
    try {
      final location = await _platform.invokeMethod<String>('saveTicketPdf', {
        'filename': filename,
        'bytes': bytes,
      });
      final context = _navigatorKey.currentContext;
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              location == null
                  ? 'PDF dibuat tetapi lokasi unduhan tidak diketahui.'
                  : 'E-tiket tersimpan di folder Downloads/Locaventure.',
            ),
          ),
        );
      }
    } on PlatformException catch (error) {
      final context = _navigatorKey.currentContext;
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? 'Gagal menyimpan e-tiket.')),
        );
      }
    } on MissingPluginException {
      final context = _navigatorKey.currentContext;
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unduh e-tiket hanya tersedia pada Android.'),
          ),
        );
      }
    }
  }

  Future<void> _login(String role, String name) async {
    setState(() {
      _role = role;
      _accountName = name;
      _tab = 0;
    });
    await _store.writeString('role', role);
    await _store.writeString('accountName', name);
  }

  Future<void> _logout() async {
    setState(() {
      _role = null;
      _accountName = '';
      _tab = 0;
    });
    await _store.writeString('role', '');
    await _store.writeString('accountName', '');
  }

  @override
  Widget build(BuildContext context) {
    final light = ColorScheme.fromSeed(
      seedColor: _primary,
      primary: _primary,
      secondary: const Color(0xFF26A69A),
      surface: const Color(0xFFF8FAF8),
    );
    final dark = ColorScheme.fromSeed(
      seedColor: _primary,
      brightness: Brightness.dark,
      primary: const Color(0xFF81C784),
      secondary: const Color(0xFF80CBC4),
    );
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Locaventure',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        colorScheme: light,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF8FAF8),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF8FAF8),
          foregroundColor: Color(0xFF263238),
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFE8EEE9)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      darkTheme: ThemeData(
        colorScheme: dark,
        useMaterial3: true,
        cardTheme: CardThemeData(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      ),
      home: _ready
          ? (_role == 'admin' || _role == 'wisatawan')
                ? _MainShell(
                    tab: _tab,
                    onTab: (value) => setState(() => _tab = value),
                    items: _items,
                    favorites: _favorites,
                    history: _history,
                    orders: _orders,
                    role: _role!,
                    accountName: _accountName,
                    themeMode: _themeMode,
                    onFavorite: _toggleFavorite,
                    onOpen: _openDetail,
                    onTheme: _setTheme,
                    onAdd: _addItem,
                    onUpdate: _updateItem,
                    onDelete: _deleteItem,
                    onBook: _addOrder,
                    onUpdateOrder: _updateOrder,
                    onDownloadTicket: _downloadTicket,
                    onLogout: _logout,
                  )
                : _LoginPage(onLogin: _login)
          : const _SplashScreen(),
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _green,
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(30),
            ),
            child: const Icon(Icons.explore, color: Colors.white, size: 52),
          ),
          const SizedBox(height: 22),
          const Text(
            'LOCAVENTURE',
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Pesona Wisata Tatar Santri Cianjur',
            style: TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 32),
          const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(color: _gold, strokeWidth: 2.5),
          ),
        ],
      ),
    ),
  );
}

class _LoginPage extends StatefulWidget {
  const _LoginPage({required this.onLogin});
  final Future<void> Function(String role, String name) onLogin;

  @override
  State<_LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<_LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final username = _username.text.trim().toLowerCase();
    final password = _password.text;
    if (username == 'admin' && password == 'admin123') {
      await widget.onLogin('admin', 'Administrator');
    } else if (username == 'wisatawan' && password == 'user123') {
      await widget.onLogin('wisatawan', 'Pengguna Wisatawan');
    } else {
      setState(() => _error = 'Username atau password tidak sesuai');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _BrandMark(size: 72),
                  const SizedBox(height: 18),
                  Text(
                    'Masuk Locaventure',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Pilih akses sesuai akun Anda',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _username,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Username wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _password,
                    obscureText: _obscure,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    validator: (value) => value == null || value.isEmpty
                        ? 'Password wajib diisi'
                        : null,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(onPressed: _submit, child: const Text('Masuk')),
                  const SizedBox(height: 18),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'Demo akun',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          SizedBox(height: 8),
                          Text('Admin: admin / admin123'),
                          Text('Wisatawan: wisatawan / user123'),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _MainShell extends StatelessWidget {
  const _MainShell({
    required this.tab,
    required this.onTab,
    required this.items,
    required this.favorites,
    required this.history,
    required this.orders,
    required this.role,
    required this.accountName,
    required this.themeMode,
    required this.onFavorite,
    required this.onOpen,
    required this.onTheme,
    required this.onAdd,
    required this.onUpdate,
    required this.onDelete,
    required this.onBook,
    required this.onUpdateOrder,
    required this.onDownloadTicket,
    required this.onLogout,
  });
  final int tab;
  final ValueChanged<int> onTab;
  final List<Wisata> items;
  final Set<String> favorites;
  final List<String> history;
  final List<WisataOrder> orders;
  final String role;
  final String accountName;
  final ThemeMode themeMode;
  final ValueChanged<Wisata> onFavorite;
  final ValueChanged<Wisata> onOpen;
  final ValueChanged<ThemeMode> onTheme;
  final Future<void> Function(Wisata) onAdd;
  final Future<void> Function(Wisata) onUpdate;
  final Future<void> Function(Wisata) onDelete;
  final Future<void> Function(WisataOrder) onBook;
  final Future<void> Function(WisataOrder) onUpdateOrder;
  final Future<void> Function(WisataOrder) onDownloadTicket;
  final Future<void> Function() onLogout;

  @override
  Widget build(BuildContext context) {
    final isAdmin = role == 'admin';
    final pages = isAdmin
        ? <Widget>[
            _AdminDashboard(
              items: items,
              orders: orders,
              accountName: accountName,
              onManage: () => onTab(1),
              onOrders: () => onTab(2),
            ),
            _ExplorePage(
              items: items,
              favorites: favorites,
              onFavorite: onFavorite,
              onOpen: onOpen,
              onAdd: onAdd,
              onUpdate: onUpdate,
              onDelete: onDelete,
              isAdmin: true,
            ),
            _OrdersPage(
              orders: orders,
              isAdmin: true,
              accountName: accountName,
              onUpdateOrder: onUpdateOrder,
              onDownloadTicket: onDownloadTicket,
            ),
            _AboutPage(
              themeMode: themeMode,
              onTheme: onTheme,
              role: role,
              accountName: accountName,
              onLogout: onLogout,
            ),
          ]
        : <Widget>[
            _HomePage(
              items: items,
              favorites: favorites,
              history: history,
              onFavorite: onFavorite,
              onOpen: onOpen,
              onExplore: () => onTab(1),
              onFavorites: () => onTab(3),
            ),
            _ExplorePage(
              items: items,
              favorites: favorites,
              onFavorite: onFavorite,
              onOpen: onOpen,
              isAdmin: false,
            ),
            _OrdersPage(
              orders: orders,
              accountName: accountName,
              onUpdateOrder: onUpdateOrder,
              onDownloadTicket: onDownloadTicket,
            ),
            _FavoritesPage(
              items: items,
              favorites: favorites,
              onFavorite: onFavorite,
              onOpen: onOpen,
            ),
            _AboutPage(
              themeMode: themeMode,
              onTheme: onTheme,
              role: role,
              accountName: accountName,
              onLogout: onLogout,
            ),
          ];
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: tab, children: pages),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: onTab,
        destinations: isAdmin
            ? const [
                NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard),
                  label: 'Dashboard',
                ),
                NavigationDestination(
                  icon: Icon(Icons.manage_accounts_outlined),
                  selectedIcon: Icon(Icons.manage_accounts),
                  label: 'Kelola',
                ),
                NavigationDestination(
                  icon: Icon(Icons.receipt_long_outlined),
                  selectedIcon: Icon(Icons.receipt_long),
                  label: 'Pesanan',
                ),
                NavigationDestination(
                  icon: Icon(Icons.admin_panel_settings_outlined),
                  selectedIcon: Icon(Icons.admin_panel_settings),
                  label: 'Akun',
                ),
              ]
            : const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: 'Beranda',
                ),
                NavigationDestination(
                  icon: Icon(Icons.travel_explore_outlined),
                  selectedIcon: Icon(Icons.travel_explore),
                  label: 'Jelajah',
                ),
                NavigationDestination(
                  icon: Icon(Icons.receipt_long_outlined),
                  selectedIcon: Icon(Icons.receipt_long),
                  label: 'Pesanan',
                ),
                NavigationDestination(
                  icon: Icon(Icons.favorite_border),
                  selectedIcon: Icon(Icons.favorite),
                  label: 'Favorit',
                ),
                NavigationDestination(
                  icon: Icon(Icons.info_outline),
                  selectedIcon: Icon(Icons.info),
                  label: 'Akun',
                ),
              ],
      ),
    );
  }
}

class _HomePage extends StatelessWidget {
  const _HomePage({
    required this.items,
    required this.favorites,
    required this.history,
    required this.onFavorite,
    required this.onOpen,
    required this.onExplore,
    required this.onFavorites,
  });
  final List<Wisata> items;
  final Set<String> favorites;
  final List<String> history;
  final ValueChanged<Wisata> onFavorite;
  final ValueChanged<Wisata> onOpen;
  final VoidCallback onExplore;
  final VoidCallback onFavorites;
  @override
  Widget build(BuildContext context) {
    final featured =
        items.where((item) => item.isFeatured).firstOrNull ?? items.firstOrNull;
    if (featured == null) {
      return const Center(child: Text('Belum ada destinasi'));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Row(
          children: [
            const _BrandMark(),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'LOCAVENTURE',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.1,
                    ),
                  ),
                  Text(
                    'Pesona Tatar Santri',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Buka favorit',
              onPressed: onFavorites,
              icon: Icon(
                Icons.favorite_border,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Text(
          'Jelajahi Keindahan\nCianjur',
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Temukan tempat menarik untuk petualanganmu berikutnya.',
          style: TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 18),
        InkWell(
          onTap: onExplore,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Row(
              children: [
                Icon(Icons.search, color: _primary),
                SizedBox(width: 10),
                Expanded(child: Text('Cari destinasi wisata...')),
                Icon(Icons.arrow_forward, size: 18),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        _HeroCard(item: featured, onTap: () => onOpen(featured)),
        const SizedBox(height: 24),
        _SectionHeading(
          title: 'Jelajahi kategori',
          action: 'Lihat semua',
          onTap: onExplore,
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: kategoriWisata
                .skip(1)
                .map(
                  (category) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      avatar: Icon(
                        _categoryIcon(category),
                        size: 17,
                        color: _primary,
                      ),
                      label: Text(category),
                      onPressed: onExplore,
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 24),
        _SectionHeading(
          title: 'Destinasi populer',
          action: 'Lihat semua',
          onTap: onExplore,
        ),
        const SizedBox(height: 12),
        ...items
            .where((item) => item.isPopular)
            .map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _WisataCard(
                  item: item,
                  favorite: favorites.contains(item.id),
                  onTap: () => onOpen(item),
                  onFavorite: () => onFavorite(item),
                ),
              ),
            ),
        if (history.isNotEmpty) ...[
          const SizedBox(height: 10),
          const _SectionHeading(title: 'Terakhir dilihat'),
          const SizedBox(height: 12),
          ...history
              .take(3)
              .map((id) => items.where((item) => item.id == id).firstOrNull)
              .whereType<Wisata>()
              .map(
                (item) => _WisataCard(
                  item: item,
                  favorite: favorites.contains(item.id),
                  onTap: () => onOpen(item),
                  onFavorite: () => onFavorite(item),
                ),
              ),
        ],
      ],
    );
  }
}

class _ExplorePage extends StatefulWidget {
  const _ExplorePage({
    required this.items,
    required this.favorites,
    required this.onFavorite,
    required this.onOpen,
    this.onAdd,
    this.onUpdate,
    this.onDelete,
    required this.isAdmin,
  });
  final List<Wisata> items;
  final Set<String> favorites;
  final ValueChanged<Wisata> onFavorite;
  final ValueChanged<Wisata> onOpen;
  final Future<void> Function(Wisata)? onAdd;
  final Future<void> Function(Wisata)? onUpdate;
  final Future<void> Function(Wisata)? onDelete;
  final bool isAdmin;
  @override
  State<_ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<_ExplorePage> {
  final _search = TextEditingController();
  String _category = kategoriSemua;
  String _sort = 'Nama A–Z';
  bool _grid = false;
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openForm({Wisata? item}) async {
    final result = await Navigator.of(context).push<Wisata>(
      MaterialPageRoute(builder: (_) => _WisataFormPage(item: item)),
    );
    if (result == null) return;
    if (item == null) {
      await widget.onAdd?.call(result);
    } else {
      await widget.onUpdate?.call(result);
    }
    if (mounted) setState(() {});
  }

  Future<void> _confirmDelete(Wisata item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus destinasi?'),
        content: Text('${item.nama} akan dihapus dari katalog.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed == true) await widget.onDelete?.call(item);
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final results = widget.items
        .where(
          (item) =>
              (_category == kategoriSemua || item.kategori == _category) &&
              '${item.nama} ${item.lokasi} ${item.kategori}'
                  .toLowerCase()
                  .contains(query),
        )
        .toList();
    if (_sort == 'Nama Z–A') results.sort((a, b) => b.nama.compareTo(a.nama));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Jelajahi Cianjur',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (widget.isAdmin)
                FilledButton.icon(
                  onPressed: () => _openForm(),
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah'),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Cari nama, lokasi, kategori',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _search.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close),
                    ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 43,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: kategoriWisata
                .map(
                  (category) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(category),
                      selected: _category == category,
                      onSelected: (_) => setState(() => _category = category),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
          child: Row(
            children: [
              Text(
                '${results.length} destinasi',
                style: const TextStyle(color: Colors.grey),
              ),
              const Spacer(),
              DropdownButton<String>(
                value: _sort,
                underline: const SizedBox(),
                items: const ['Nama A–Z', 'Nama Z–A']
                    .map(
                      (value) => DropdownMenuItem(
                        value: value,
                        child: Text(
                          value,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _sort = value ?? _sort),
              ),
              IconButton(
                tooltip: _grid ? 'Tampilan daftar' : 'Tampilan grid',
                onPressed: () => setState(() => _grid = !_grid),
                icon: Icon(_grid ? Icons.view_list : Icons.grid_view),
              ),
            ],
          ),
        ),
        Expanded(
          child: results.isEmpty
              ? const _EmptyState(
                  icon: Icons.search_off,
                  title: 'Destinasi tidak ditemukan',
                  message: 'Coba kata kunci atau kategori lain.',
                )
              : _grid
              ? GridView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 18),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: .82,
                  ),
                  itemCount: results.length,
                  itemBuilder: (context, index) => _GridWisataCard(
                    item: results[index],
                    favorite: widget.favorites.contains(results[index].id),
                    onTap: () => widget.onOpen(results[index]),
                    onFavorite: () => widget.onFavorite(results[index]),
                    onEdit: widget.isAdmin
                        ? () => _openForm(item: results[index])
                        : null,
                    onDelete: widget.isAdmin
                        ? () => _confirmDelete(results[index])
                        : null,
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 18),
                  itemCount: results.length,
                  itemBuilder: (context, index) {
                    final item = results[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _WisataCard(
                        item: item,
                        favorite: widget.favorites.contains(item.id),
                        onTap: () => widget.onOpen(item),
                        onFavorite: () => widget.onFavorite(item),
                        onEdit: widget.isAdmin
                            ? () => _openForm(item: item)
                            : null,
                        onDelete: widget.isAdmin
                            ? () => _confirmDelete(item)
                            : null,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _FavoritesPage extends StatefulWidget {
  const _FavoritesPage({
    required this.items,
    required this.favorites,
    required this.onFavorite,
    required this.onOpen,
  });
  final List<Wisata> items;
  final Set<String> favorites;
  final ValueChanged<Wisata> onFavorite;
  final ValueChanged<Wisata> onOpen;
  @override
  State<_FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<_FavoritesPage> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final items = widget.items
        .where(
          (item) =>
              widget.favorites.contains(item.id) &&
              item.nama.toLowerCase().contains(_query.toLowerCase()),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          child: Text(
            'Wisata Favorit',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            onChanged: (value) => setState(() => _query = value),
            decoration: const InputDecoration(
              hintText: 'Cari favorit',
              prefixIcon: Icon(Icons.search),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: items.isEmpty
              ? const _EmptyState(
                  icon: Icons.favorite_border,
                  title: 'Belum ada favorit',
                  message: 'Simpan destinasi yang ingin kamu kunjungi.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: items.length,
                  itemBuilder: (context, i) {
                    final item = items[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _WisataCard(
                        item: item,
                        favorite: true,
                        onTap: () => widget.onOpen(item),
                        onFavorite: () => widget.onFavorite(item),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _AdminDashboard extends StatelessWidget {
  const _AdminDashboard({
    required this.items,
    required this.orders,
    required this.accountName,
    required this.onManage,
    required this.onOrders,
  });
  final List<Wisata> items;
  final List<WisataOrder> orders;
  final String accountName;
  final VoidCallback onManage;
  final VoidCallback onOrders;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Text(
        'Halo, $accountName',
        style: Theme.of(
          context,
        ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 4),
      const Text(
        'Ringkasan operasional Locaventure',
        style: TextStyle(color: Colors.grey),
      ),
      const SizedBox(height: 18),
      Row(
        children: [
          Expanded(
            child: _StatCard(
              icon: Icons.place_outlined,
              value: '${items.length}',
              label: 'Destinasi',
              color: _primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _StatCard(
              icon: Icons.receipt_long_outlined,
              value: '${orders.length}',
              label: 'Pesanan',
              color: const Color(0xFF1976D2),
            ),
          ),
        ],
      ),
      const SizedBox(height: 18),
      const _SectionHeading(title: 'Menu pengelolaan'),
      const SizedBox(height: 10),
      Card(
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: _mint,
            child: Icon(Icons.edit_location_alt_outlined, color: _primary),
          ),
          title: Text('Kelola katalog destinasi'),
          subtitle: Text('Tambah, edit, dan hapus wisata'),
          trailing: Icon(Icons.chevron_right),
          onTap: onManage,
        ),
      ),
      const SizedBox(height: 8),
      Card(
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: Color(0xFFE3F2FD),
            child: Icon(Icons.payments_outlined, color: Color(0xFF1976D2)),
          ),
          title: Text('Pantau pesanan wisatawan'),
          subtitle: Text('Status dan riwayat pemesanan'),
          trailing: Icon(Icons.chevron_right),
          onTap: onOrders,
        ),
      ),
    ],
  );
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });
  final IconData icon;
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(height: 10),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(label, style: const TextStyle(color: Colors.grey)),
        ],
      ),
    ),
  );
}

class _AdminPaymentInstructionsDialog extends StatefulWidget {
  const _AdminPaymentInstructionsDialog();

  @override
  State<_AdminPaymentInstructionsDialog> createState() =>
      _AdminPaymentInstructionsDialogState();
}

class _AdminPaymentInstructionsDialogState
    extends State<_AdminPaymentInstructionsDialog> {
  final _formKey = GlobalKey<FormState>();
  final _instructions = TextEditingController();

  @override
  void dispose() {
    _instructions.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Setujui pesanan'),
    content: Form(
      key: _formKey,
      child: TextFormField(
        controller: _instructions,
        minLines: 2,
        maxLines: 4,
        decoration: const InputDecoration(
          labelText: 'Instruksi pembayaran',
          hintText: 'Masukkan rekening atau metode pembayaran resmi',
        ),
        validator: (value) => value == null || value.trim().isEmpty
            ? 'Instruksi pembayaran wajib diisi'
            : null,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () {
          if (_formKey.currentState!.validate()) {
            Navigator.pop(context, _instructions.text.trim());
          }
        },
        child: const Text('Kirim instruksi'),
      ),
    ],
  );
}

class _TravelerPaymentReferenceDialog extends StatefulWidget {
  const _TravelerPaymentReferenceDialog({required this.paymentInstructions});
  final String? paymentInstructions;

  @override
  State<_TravelerPaymentReferenceDialog> createState() =>
      _TravelerPaymentReferenceDialogState();
}

class _TravelerPaymentReferenceDialogState
    extends State<_TravelerPaymentReferenceDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reference = TextEditingController();

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Konfirmasi pembayaran'),
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.paymentInstructions ?? 'Hubungi admin untuk instruksi.'),
          const SizedBox(height: 14),
          TextFormField(
            controller: _reference,
            decoration: const InputDecoration(
              labelText: 'Nomor referensi / catatan transfer',
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Isi nomor referensi atau catatan pembayaran'
                : null,
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () {
          if (_formKey.currentState!.validate()) {
            Navigator.pop(context, _reference.text.trim());
          }
        },
        child: const Text('Kirim ke admin'),
      ),
    ],
  );
}

class _OrdersPage extends StatelessWidget {
  const _OrdersPage({
    required this.orders,
    required this.accountName,
    required this.onUpdateOrder,
    required this.onDownloadTicket,
    this.isAdmin = false,
  });
  final List<WisataOrder> orders;
  final String accountName;
  final Future<void> Function(WisataOrder) onUpdateOrder;
  final Future<void> Function(WisataOrder) onDownloadTicket;
  final bool isAdmin;

  Future<void> _approveOrder(BuildContext context, WisataOrder order) async {
    final instructions = await showDialog<String>(
      context: context,
      builder: (_) => const _AdminPaymentInstructionsDialog(),
    );
    if (instructions == null) return;
    await onUpdateOrder(
      order.copyWith(
        status: _orderWaitingPayment,
        paymentInstructions: instructions,
      ),
    );
  }

  Future<void> _submitPaymentReference(
    BuildContext context,
    WisataOrder order,
  ) async {
    final response = await showDialog<String>(
      context: context,
      builder: (_) => _TravelerPaymentReferenceDialog(
        paymentInstructions: order.paymentInstructions,
      ),
    );
    if (response == null) return;
    await onUpdateOrder(
      order.copyWith(
        status: _orderWaitingVerification,
        paymentReference: response,
      ),
    );
  }

  Future<void> _verifyPayment(BuildContext context, WisataOrder order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Verifikasi pembayaran'),
        content: Text('Terbitkan tiket untuk ${order.namaPemesan}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Periksa lagi'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Verifikasi & terbitkan tiket'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await onUpdateOrder(
      order.copyWith(status: _orderTicketIssued, isPaid: true),
    );
  }

  Future<void> _setPaymentStatus(WisataOrder order, bool isPaid) async {
    await onUpdateOrder(
      order.copyWith(
        isPaid: isPaid,
        status: isPaid
            ? _orderTicketIssued
            : order.paymentReference != null
            ? _orderWaitingVerification
            : order.paymentInstructions != null
            ? _orderWaitingPayment
            : order.status,
      ),
    );
  }

  Future<void> _rejectOrder(BuildContext context, WisataOrder order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Tolak pesanan?'),
        content: Text('Pesanan ${order.namaWisata} akan ditolak.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Tolak pesanan'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await onUpdateOrder(order.copyWith(status: _orderRejected));
  }

  @override
  Widget build(BuildContext context) {
    final visibleOrders = isAdmin
        ? orders
        : orders
              .where(
                (order) =>
                    order.akunPemesan == accountName ||
                    (order.akunPemesan == null &&
                        order.namaPemesan == accountName),
              )
              .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          child: Text(
            isAdmin ? 'Pesanan Wisatawan' : 'Pesanan Saya',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        Expanded(
          child: visibleOrders.isEmpty
              ? const _EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'Belum ada pesanan',
                  message: 'Pesanan tiket wisata akan muncul di sini.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: visibleOrders.length,
                  itemBuilder: (context, index) {
                    final order = visibleOrders[index];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const CircleAvatar(
                                  backgroundColor: _mint,
                                  child: Icon(
                                    Icons.confirmation_number_outlined,
                                    color: _primary,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    order.namaWisata,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Text(
                                  order.hargaTiket ?? 'Harga belum tersedia',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '${order.jumlahTiket} tiket · ${_formatDate(order.tanggalKunjungan)}',
                            ),
                            const SizedBox(height: 4),
                            Text('Nama: ${order.namaPemesan}'),
                            if (isAdmin && order.nikPemesan.isNotEmpty)
                              Text('NIK: ${order.nikPemesan}'),
                            Text('Telepon: ${order.nomorTelepon}'),
                            Text('Alamat: ${order.alamatPemesan}'),
                            const SizedBox(height: 6),
                            Text(
                              order.status,
                              style: TextStyle(
                                color: order.status == _orderTicketIssued
                                    ? _primary
                                    : order.status == _orderRejected
                                    ? Colors.red
                                    : const Color(0xFFEF6C00),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (order.paymentInstructions != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Instruksi admin: ${order.paymentInstructions}',
                              ),
                            ],
                            if (order.paymentReference != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Referensi pembayaran: ${order.paymentReference}',
                              ),
                            ],
                            if (isAdmin) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Checkbox(
                                    value: order.isPaid,
                                    onChanged:
                                        order.status ==
                                                _orderWaitingVerification ||
                                            order.status == _orderTicketIssued
                                        ? (value) => _setPaymentStatus(
                                            order,
                                            value ?? false,
                                          )
                                        : null,
                                  ),
                                  Text(order.isPaid ? 'Lunas' : 'Belum lunas'),
                                ],
                              ),
                            ],
                            if (isAdmin &&
                                order.status == _orderWaitingAdmin) ...[
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                children: [
                                  FilledButton(
                                    onPressed: () =>
                                        _approveOrder(context, order),
                                    child: const Text(
                                      'Setujui & kirim instruksi',
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        _rejectOrder(context, order),
                                    child: const Text('Tolak'),
                                  ),
                                ],
                              ),
                            ],
                            if (isAdmin &&
                                order.status == _orderWaitingVerification) ...[
                              const SizedBox(height: 10),
                              FilledButton.icon(
                                onPressed: () => _verifyPayment(context, order),
                                icon: const Icon(Icons.verified_outlined),
                                label: const Text(
                                  'Verifikasi & terbitkan tiket',
                                ),
                              ),
                              TextButton(
                                onPressed: () => _rejectOrder(context, order),
                                child: const Text('Tolak pembayaran'),
                              ),
                            ],
                            if (!isAdmin &&
                                order.status == _orderWaitingPayment) ...[
                              const SizedBox(height: 10),
                              FilledButton(
                                onPressed: () =>
                                    _submitPaymentReference(context, order),
                                child: const Text(
                                  'Kirim konfirmasi pembayaran',
                                ),
                              ),
                            ],
                            if (!isAdmin && order.isPaid) ...[
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed: () => onDownloadTicket(order),
                                  icon: const Icon(Icons.download_outlined),
                                  label: const Text('Unduh e-tiket PDF'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _AboutPage extends StatelessWidget {
  const _AboutPage({
    required this.themeMode,
    required this.onTheme,
    required this.role,
    required this.accountName,
    required this.onLogout,
  });
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onTheme;
  final String role;
  final String accountName;
  final Future<void> Function() onLogout;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      const _BrandMark(size: 62),
      const SizedBox(height: 14),
      Card(
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: role == 'admin' ? const Color(0xFFE3F2FD) : _mint,
            child: Icon(
              role == 'admin'
                  ? Icons.admin_panel_settings_outlined
                  : Icons.person_outline,
              color: role == 'admin' ? const Color(0xFF1976D2) : _primary,
            ),
          ),
          title: Text(accountName),
          subtitle: Text(role == 'admin' ? 'Administrator' : 'Wisatawan'),
        ),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: onLogout,
        icon: const Icon(Icons.logout),
        label: const Text('Keluar'),
      ),
      const SizedBox(height: 18),
      Text(
        'Akun Locaventure',
        style: Theme.of(
          context,
        ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 8),
      const Text(
        'Pesona Wisata Tatar Santri Cianjur',
        style: TextStyle(color: _primary, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 12),
      const Text(
        'Locaventure merupakan platform informasi wisata yang membantu masyarakat dan wisatawan menemukan beragam destinasi di Kabupaten Cianjur. Pengguna dapat menjelajahi wisata berdasarkan kategori, melihat lokasi dan informasi kunjungan, menyimpan destinasi favorit, serta mengajukan pemesanan tiket dan memantau statusnya. Katalog ini juga menjadi sarana promosi potensi alam, budaya, dan rekreasi lokal. Informasi harga, jam operasional, dan ketentuan kunjungan dapat berubah, sehingga wisatawan tetap disarankan mengonfirmasi detail terbaru kepada admin atau pengelola destinasi sebelum berangkat.',
      ),
      const SizedBox(height: 22),
      const _SectionHeading(title: 'Visi'),
      const SizedBox(height: 8),
      const Text(
        'Menjadi platform informasi dan promosi wisata Kabupaten Cianjur yang mudah diakses, informatif, dan tepercaya, serta mendorong pengembangan pariwisata lokal yang berkelanjutan dan memberi manfaat bagi masyarakat.',
      ),
      const SizedBox(height: 18),
      const _SectionHeading(title: 'Misi'),
      const SizedBox(height: 8),
      const Text(
        'Menyediakan katalog destinasi wisata Cianjur dengan informasi yang jelas dan dapat diperbarui; membantu wisatawan mencari destinasi sesuai minat dan merencanakan kunjungan; mendukung promosi potensi alam, sejarah, budaya, dan rekreasi lokal secara bertanggung jawab; serta memfasilitasi komunikasi pemesanan antara wisatawan dan admin. Informasi yang belum dikonfirmasi akan ditampilkan secara terbuka agar pengguna dapat memeriksa kembali kepada pengelola.',
      ),
      const SizedBox(height: 22),
      const _SectionHeading(title: 'Tampilan aplikasi'),
      const SizedBox(height: 8),
      SegmentedButton<ThemeMode>(
        segments: const [
          ButtonSegment(
            value: ThemeMode.light,
            label: Text('Terang'),
            icon: Icon(Icons.light_mode),
          ),
          ButtonSegment(
            value: ThemeMode.dark,
            label: Text('Gelap'),
            icon: Icon(Icons.dark_mode),
          ),
        ],
        selected: {themeMode},
        onSelectionChanged: (selected) => onTheme(selected.first),
      ),
      const SizedBox(height: 22),
      const Center(
        child: Text(
          'Flutter · Dart · Material 3\n© Locaventure 2026',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey, height: 1.6),
        ),
      ),
    ],
  );
}

class _WisataFormPage extends StatefulWidget {
  const _WisataFormPage({this.item});
  final Wisata? item;

  @override
  State<_WisataFormPage> createState() => _WisataFormPageState();
}

class _WisataFormPageState extends State<_WisataFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nama;
  late final TextEditingController _lokasi;
  late final TextEditingController _alamat;
  late final TextEditingController _deskripsi;
  late final TextEditingController _harga;
  late final TextEditingController _jamBuka;
  late final TextEditingController _rating;
  late final TextEditingController _gambar;
  late String _kategori;
  late bool _featured;
  late bool _popular;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _nama = TextEditingController(text: item?.nama);
    _lokasi = TextEditingController(text: item?.lokasi);
    _alamat = TextEditingController(text: item?.alamat);
    _deskripsi = TextEditingController(text: item?.deskripsi);
    _harga = TextEditingController(text: item?.hargaTiket);
    _jamBuka = TextEditingController(text: item?.jamBuka);
    _rating = TextEditingController(text: item?.rating?.toStringAsFixed(1));
    _gambar = TextEditingController(text: item?.gambar);
    _kategori = item?.kategori ?? 'Alam & Curug';
    _featured = item?.isFeatured ?? false;
    _popular = item?.isPopular ?? false;
  }

  @override
  void dispose() {
    _nama.dispose();
    _lokasi.dispose();
    _alamat.dispose();
    _deskripsi.dispose();
    _harga.dispose();
    _jamBuka.dispose();
    _rating.dispose();
    _gambar.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final item = widget.item;
    final id = item?.id ?? 'wisata-${DateTime.now().millisecondsSinceEpoch}';
    final rating = double.tryParse(_rating.text.trim());
    Navigator.of(context).pop(
      Wisata(
        id: id,
        nama: _nama.text.trim(),
        kategori: _kategori,
        lokasi: _lokasi.text.trim(),
        alamat: _alamat.text.trim().isEmpty ? null : _alamat.text.trim(),
        hargaTiket: _harga.text.trim().isEmpty ? null : _harga.text.trim(),
        jamBuka: _jamBuka.text.trim().isEmpty ? null : _jamBuka.text.trim(),
        deskripsi: _deskripsi.text.trim(),
        gambar: _gambar.text.trim().isEmpty ? null : _gambar.text.trim(),
        rating: rating,
        isFeatured: _featured,
        isPopular: _popular,
        galeri: item?.galeri ?? const [],
        fasilitas: item?.fasilitas ?? const [],
        latitude: item?.latitude,
        longitude: item?.longitude,
        kontak: item?.kontak,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.item == null ? 'Tambah destinasi' : 'Edit destinasi'),
    ),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
        children: [
          TextFormField(
            controller: _nama,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: 'Nama destinasi'),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Nama wajib diisi'
                : null,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _kategori,
            decoration: const InputDecoration(labelText: 'Kategori'),
            items: kategoriWisata
                .where((category) => category != kategoriSemua)
                .map(
                  (category) =>
                      DropdownMenuItem(value: category, child: Text(category)),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) setState(() => _kategori = value);
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _lokasi,
            decoration: const InputDecoration(labelText: 'Lokasi'),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Lokasi wajib diisi'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _alamat,
            decoration: const InputDecoration(labelText: 'Alamat'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _deskripsi,
            minLines: 3,
            maxLines: 5,
            decoration: const InputDecoration(labelText: 'Deskripsi'),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Deskripsi wajib diisi'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _harga,
            decoration: const InputDecoration(labelText: 'Harga tiket'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _jamBuka,
            decoration: const InputDecoration(labelText: 'Jam operasional'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _gambar,
            decoration: const InputDecoration(
              labelText: 'Path gambar asset',
              hintText: 'assets/images/curug-cikondang.jpg',
              helperText: 'Simpan file gambar di folder assets/images/',
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _rating,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Rating'),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Destinasi unggulan'),
            value: _featured,
            onChanged: (value) => setState(() => _featured = value),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Destinasi populer'),
            value: _popular,
            onChanged: (value) => setState(() => _popular = value),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_outlined),
            label: Text(
              widget.item == null ? 'Tambah destinasi' : 'Simpan perubahan',
            ),
          ),
        ],
      ),
    ),
  );
}

class _WisataImage extends StatelessWidget {
  const _WisataImage({
    required this.assetPath,
    required this.icon,
    required this.iconSize,
    required this.borderRadius,
  });
  final String? assetPath;
  final IconData icon;
  final double iconSize;
  final BorderRadius borderRadius;

  Widget _placeholder() => Container(
    color: _mint,
    alignment: Alignment.center,
    child: Icon(icon, color: _primary, size: iconSize),
  );

  @override
  Widget build(BuildContext context) {
    final path = assetPath?.trim();
    return ClipRRect(
      borderRadius: borderRadius,
      child: path == null || path.isEmpty
          ? _placeholder()
          : Image.asset(
              path,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => _placeholder(),
            ),
    );
  }
}

class _BookingPage extends StatefulWidget {
  const _BookingPage({required this.item, required this.accountName});
  final Wisata item;
  final String accountName;

  @override
  State<_BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<_BookingPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  final _nik = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  DateTime? _visitDate;
  int _ticketCount = 1;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.accountName);
  }

  @override
  void dispose() {
    _name.dispose();
    _nik.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _chooseDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: _visitDate ?? today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
      helpText: 'Pilih tanggal kunjungan',
    );
    if (selected != null) setState(() => _visitDate = selected);
  }

  Future<void> _confirmBooking() async {
    if (!_formKey.currentState!.validate()) return;
    final date = _visitDate;
    if (date == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi pemesanan'),
        content: Text(
          '${widget.item.nama}\n'
          'Tanggal: ${_formatDate(date)}\n'
          'Jumlah tiket: $_ticketCount\n'
          'Nama: ${_name.text.trim()}\n'
          'NIK: ${_nik.text.trim()}\n'
          'Telepon: ${_phone.text.trim()}\n'
          'Alamat: ${_address.text.trim()}\n'
          'Harga per tiket: ${widget.item.hargaTiket ?? 'Konfirmasi di lokasi'}\n\n'
          'Admin akan mengirim instruksi pembayaran setelah menyetujui pesanan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Periksa lagi'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Konfirmasi pesanan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    Navigator.of(context).pop(
      WisataOrder(
        id: 'order-${DateTime.now().microsecondsSinceEpoch}',
        wisataId: widget.item.id,
        namaWisata: widget.item.nama,
        lokasi: widget.item.lokasi,
        tanggalKunjungan: date,
        jumlahTiket: _ticketCount,
        namaPemesan: _name.text.trim(),
        status: _orderWaitingAdmin,
        hargaTiket: widget.item.hargaTiket,
        nomorTelepon: _phone.text.trim(),
        nikPemesan: _nik.text.trim(),
        alamatPemesan: _address.text.trim(),
        akunPemesan: widget.accountName,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pesan tiket wisata')),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SizedBox(
            height: 170,
            child: _WisataImage(
              assetPath: widget.item.gambar,
              icon: _categoryIcon(widget.item.kategori),
              iconSize: 64,
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            widget.item.nama,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(widget.item.lokasi, style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 24),
          const Text(
            'Data pemesan',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nama',
              prefixIcon: Icon(Icons.person_outline),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Nama wajib diisi'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _nik,
            keyboardType: TextInputType.number,
            maxLength: 16,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'NIK',
              prefixIcon: Icon(Icons.badge_outlined),
              helperText: 'Masukkan 16 digit NIK',
            ),
            validator: (value) => value == null || value.length != 16
                ? 'NIK harus terdiri dari 16 angka'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            maxLength: 15,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Nomor telepon',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
            validator: (value) {
              final digits = value?.replaceAll(RegExp(r'\D'), '') ?? '';
              return digits.length < 8
                  ? 'Masukkan nomor telepon yang valid'
                  : null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _address,
            textCapitalization: TextCapitalization.sentences,
            minLines: 2,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Alamat lengkap',
              prefixIcon: Icon(Icons.home_outlined),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Alamat wajib diisi'
                : null,
          ),
          const SizedBox(height: 24),
          const Text(
            'Tanggal kunjungan',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _chooseDate,
            icon: const Icon(Icons.calendar_month_outlined),
            label: Text(
              _visitDate == null
                  ? 'Pilih tanggal kunjungan'
                  : _formatDate(_visitDate!),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Jumlah tiket',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          Row(
            children: [
              IconButton(
                tooltip: 'Kurangi tiket',
                onPressed: _ticketCount > 1
                    ? () => setState(() => _ticketCount--)
                    : null,
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text(
                '$_ticketCount',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              IconButton(
                tooltip: 'Tambah tiket',
                onPressed: _ticketCount < 20
                    ? () => setState(() => _ticketCount++)
                    : null,
                icon: const Icon(Icons.add_circle_outline),
              ),
              const Text('orang'),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.confirmation_number_outlined),
              title: const Text('Harga tiket per orang'),
              subtitle: Text(
                widget.item.hargaTiket ?? 'Informasi harga belum tersedia',
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Setelah pesanan dikonfirmasi admin, instruksi pembayaran akan tampil di halaman Pesanan.',
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    ),
    bottomNavigationBar: SafeArea(
      minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: FilledButton(
        onPressed: _visitDate == null ? null : _confirmBooking,
        child: const Text('Lanjutkan pemesanan'),
      ),
    ),
  );
}

class _DetailPage extends StatefulWidget {
  const _DetailPage({
    required this.item,
    required this.isFavorite,
    required this.onFavorite,
    required this.accountName,
    required this.isTraveler,
    required this.onBook,
  });
  final Wisata item;
  final bool isFavorite;
  final VoidCallback onFavorite;
  final String accountName;
  final bool isTraveler;
  final Future<void> Function(WisataOrder) onBook;

  @override
  State<_DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<_DetailPage> {
  late bool _isFavorite;
  Wisata get item => widget.item;

  @override
  void initState() {
    super.initState();
    _isFavorite = widget.isFavorite;
  }

  void _toggleFavorite() {
    setState(() => _isFavorite = !_isFavorite);
    widget.onFavorite();
  }

  Future<void> _showBooking(BuildContext context) async {
    final order = await Navigator.of(context).push<WisataOrder>(
      MaterialPageRoute(
        builder: (_) =>
            _BookingPage(item: item, accountName: widget.accountName),
      ),
    );
    if (order == null) return;
    await widget.onBook(order);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Pesanan dikirim ke admin untuk dikonfirmasi.'),
      ),
    );
  }

  Future<void> _action(String action, BuildContext context) async {
    try {
      await _platform.invokeMethod<void>(action, {
        'name': item.nama,
        'description': item.deskripsi,
        'latitude': item.latitude,
        'longitude': item.longitude,
      });
    } on PlatformException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? 'Fitur belum tersedia.')),
        );
      }
    } on MissingPluginException {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Fitur hanya tersedia pada Android.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Detail destinasi'),
      actions: [
        IconButton(
          tooltip: _isFavorite ? 'Hapus favorit' : 'Tambah favorit',
          onPressed: _toggleFavorite,
          icon: Icon(
            _isFavorite ? Icons.favorite : Icons.favorite_border,
            color: _isFavorite ? Colors.red : null,
          ),
        ),
        IconButton(
          tooltip: 'Bagikan destinasi',
          onPressed: () => _action('share', context),
          icon: const Icon(Icons.share),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
      children: [
        SizedBox(
          height: 225,
          child: _WisataImage(
            assetPath: item.gambar,
            icon: Icons.landscape_outlined,
            iconSize: 88,
            borderRadius: BorderRadius.circular(24),
          ),
        ),
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerLeft,
          child: Chip(
            avatar: Icon(_categoryIcon(item.kategori), size: 16),
            label: Text(item.kategori),
          ),
        ),
        Text(
          item.nama,
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 7),
        Row(
          children: [
            const Icon(Icons.place_outlined, color: _primary, size: 19),
            const SizedBox(width: 4),
            Expanded(child: Text(item.lokasi)),
          ],
        ),
        const SizedBox(height: 20),
        const _SectionHeading(title: 'Tentang destinasi'),
        const SizedBox(height: 8),
        Text(item.deskripsi),
        const SizedBox(height: 18),
        _InfoLine(
          icon: Icons.confirmation_number_outlined,
          label: 'Harga tiket',
          value: item.hargaTiket ?? 'Informasi belum tersedia',
        ),
        _InfoLine(
          icon: Icons.schedule_outlined,
          label: 'Jam operasional',
          value: item.jamBuka ?? 'Informasi belum tersedia',
        ),
        _InfoLine(
          icon: Icons.location_on_outlined,
          label: 'Alamat',
          value: item.alamat ?? 'Informasi belum tersedia',
        ),
        _InfoLine(
          icon: Icons.star_outline,
          label: 'Rating',
          value: item.rating?.toStringAsFixed(1) ?? 'Informasi belum tersedia',
        ),
        _InfoLine(
          icon: Icons.wifi_tethering_outlined,
          label: 'Fasilitas',
          value: item.fasilitas.isEmpty
              ? 'Informasi belum tersedia'
              : item.fasilitas.join(', '),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: item.latitude == null || item.longitude == null
              ? null
              : () => _action('maps', context),
          icon: const Icon(Icons.directions),
          label: Text(
            item.latitude == null
                ? 'Lokasi belum tersedia'
                : 'Buka rute Google Maps',
          ),
        ),
        if (widget.isTraveler) ...[
          const SizedBox(height: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1976D2),
            ),
            onPressed: () => _showBooking(context),
            icon: const Icon(Icons.confirmation_number_outlined),
            label: const Text('Pesan tiket sekarang'),
          ),
        ],
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _action('share', context),
          icon: const Icon(Icons.share_outlined),
          label: const Text('Bagikan destinasi'),
        ),
      ],
    ),
  );
}

class _WisataCard extends StatelessWidget {
  const _WisataCard({
    required this.item,
    required this.favorite,
    required this.onTap,
    required this.onFavorite,
    this.onEdit,
    this.onDelete,
  });
  final Wisata item;
  final bool favorite;
  final VoidCallback onTap;
  final VoidCallback onFavorite;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            SizedBox(
              width: 82,
              height: 82,
              child: _WisataImage(
                assetPath: item.gambar,
                icon: _categoryIcon(item.kategori),
                iconSize: 34,
                borderRadius: BorderRadius.circular(15),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.nama,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.kategori,
                    style: const TextStyle(color: _primary, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.lokasi,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    item.hargaTiket ?? 'Harga belum tersedia',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: favorite ? 'Hapus favorit' : 'Tambah favorit',
                  onPressed: onFavorite,
                  icon: Icon(
                    favorite ? Icons.favorite : Icons.favorite_border,
                    color: favorite ? Colors.red : Colors.grey,
                  ),
                ),
                if (onEdit != null || onDelete != null)
                  PopupMenuButton<String>(
                    tooltip: 'Kelola destinasi',
                    onSelected: (value) {
                      if (value == 'edit') onEdit?.call();
                      if (value == 'delete') onDelete?.call();
                    },
                    itemBuilder: (_) => [
                      if (onEdit != null)
                        const PopupMenuItem(value: 'edit', child: Text('Edit')),
                      if (onDelete != null)
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Hapus'),
                        ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _GridWisataCard extends StatelessWidget {
  const _GridWisataCard({
    required this.item,
    required this.favorite,
    required this.onTap,
    required this.onFavorite,
    this.onEdit,
    this.onDelete,
  });
  final Wisata item;
  final bool favorite;
  final VoidCallback onTap;
  final VoidCallback onFavorite;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                _WisataImage(
                  assetPath: item.gambar,
                  icon: _categoryIcon(item.kategori),
                  iconSize: 48,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                ),
                Positioned(
                  right: 2,
                  top: 2,
                  child: IconButton(
                    onPressed: onFavorite,
                    icon: Icon(
                      favorite ? Icons.favorite : Icons.favorite_border,
                      color: favorite ? Colors.red : _green,
                    ),
                  ),
                ),
                if (onEdit != null || onDelete != null)
                  Positioned(
                    left: 2,
                    top: 2,
                    child: PopupMenuButton<String>(
                      tooltip: 'Kelola destinasi',
                      onSelected: (value) {
                        if (value == 'edit') onEdit?.call();
                        if (value == 'delete') onDelete?.call();
                      },
                      itemBuilder: (_) => [
                        if (onEdit != null)
                          const PopupMenuItem(
                            value: 'edit',
                            child: Text('Edit'),
                          ),
                        if (onDelete != null)
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Hapus'),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.nama,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  item.kategori,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: _primary),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.item, required this.onTap});
  final Wisata item;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(24),
    child: Container(
      height: 190,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_green, Color(0xFF388E3C)],
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Stack(
        children: [
          const Positioned(
            right: -6,
            top: 4,
            child: Icon(Icons.landscape, size: 108, color: Color(0x33FFFFFF)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'DESTINASI UNGGULAN',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                item.nama,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Kenali pesona alam dan budaya Cianjur',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const SizedBox(height: 12),
              const Row(
                children: [
                  Text(
                    'Jelajahi sekarang',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(width: 6),
                  Icon(Icons.arrow_forward, color: _gold, size: 18),
                ],
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({this.size = 42});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: _green,
      borderRadius: BorderRadius.circular(size * .32),
    ),
    child: Icon(Icons.explore, color: Colors.white, size: size * .62),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, this.action, this.onTap});
  final String title;
  final String? action;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
      if (action != null) TextButton(onPressed: onTap, child: Text(action!)),
    ],
  );
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: _primary, size: 20),
        const SizedBox(width: 12),
        SizedBox(
          width: 112,
          child: Text(label, style: const TextStyle(color: Colors.grey)),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });
  final IconData icon;
  final String title;
  final String message;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 54, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
          ),
          const SizedBox(height: 5),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey),
          ),
        ],
      ),
    ),
  );
}

IconData _categoryIcon(String category) => switch (category) {
  'Alam & Curug' => Icons.water_drop_outlined,
  'Sejarah & Budaya' => Icons.account_balance_outlined,
  'Pantai' => Icons.beach_access_outlined,
  'Taman Rekreasi' => Icons.local_florist_outlined,
  'Perairan & Waduk' => Icons.water_outlined,
  _ => Icons.explore_outlined,
};

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';
