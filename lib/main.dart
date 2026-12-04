import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';

bool isFirebaseReady = false;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'AIzaSyCyDZCXCzHHOsiaHt-dAlaGGuLtj4CB17g',
        appId: '1:1085710292409:android:65562b30756dde6b341268',
        messagingSenderId: '1085710292409',
        projectId: 'tecprorealod',
        databaseURL: 'https://tecprorealod-default-rtdb.asia-southeast1.firebasedatabase.app',
      ),
    ).timeout(const Duration(seconds: 6));
    isFirebaseReady = true;
  } catch (e) {
    debugPrint('Firebase init error: $e');
  }
  runApp(const TecProReloadApp());
}

class TecProReloadApp extends StatelessWidget {
  const TecProReloadApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TecPro Reload',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0D47A1)),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF4F6FA),
      ),
      home: const MainHomeScreen(),
    );
  }
}

class MainHomeScreen extends StatefulWidget {
  const MainHomeScreen({super.key});

  @override
  State<MainHomeScreen> createState() => _MainHomeScreenState();
}

class _MainHomeScreenState extends State<MainHomeScreen> with WidgetsBindingObserver {
  int _selectedIndex = 0;

  final _phoneController = TextEditingController();
  final _amountController = TextEditingController();
  final _customerNameController = TextEditingController();

  String _selectedNetwork = 'Dialog';
  bool _isCredit = false;
  bool _isLoading = false;

  Map<String, dynamic>? _pendingReload;
  bool _waitingForDialerReturn = false;

  String? _lastSavedKey;
  double? _lastSavedAmount;
  String? _lastSavedPhone;
  Timer? _undoHideTimer;

  final _ussdControllers = {
    'Dialog': TextEditingController(text: '*123*{num}*{amt}*{pin}#'),
    'Mobitel': TextEditingController(text: '*102*{num}*{amt}*{pin}#'),
    'Hutch': TextEditingController(text: '*344*{num}*{amt}*{pin}#'),
    'Airtel': TextEditingController(text: '*555*{num}*{amt}*{pin}#'),
  };

  final _pinControllers = {
    'Dialog': TextEditingController(text: '1234'),
    'Mobitel': TextEditingController(text: '1234'),
    'Hutch': TextEditingController(text: '1234'),
    'Airtel': TextEditingController(text: '1234'),
  };

  DatabaseReference? get _dbRef =>
      isFirebaseReady ? FirebaseDatabase.instance.ref('reloads') : null;

  List _transactions = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadUssdSettings();
    _listenToTransactions();
  }

  @override
  void dispose() {
    _undoHideTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _phoneController.dispose();
    _amountController.dispose();
    _customerNameController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _waitingForDialerReturn && _pendingReload != null) {
      _waitingForDialerReturn = false;
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted && _pendingReload != null) {
          _showReloadConfirmationDialog();
        }
      });
    }
  }

  Future<void> _loadUssdSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      for (var net in ['Dialog', 'Mobitel', 'Hutch', 'Airtel']) {
        _ussdControllers[net]!.text = prefs.getString('ussd_$net') ?? _ussdControllers[net]!.text;
        _pinControllers[net]!.text = prefs.getString('pin_$net') ?? _pinControllers[net]!.text;
      }
    });
  }

  Future<void> _saveUssdSettings() async {
    final prefs = await SharedPreferences.getInstance();
    for (var net in ['Dialog', 'Mobitel', 'Hutch', 'Airtel']) {
      await prefs.setString('ussd_$net', _ussdControllers[net]!.text.trim());
      await prefs.setString('pin_$net', _pinControllers[net]!.text.trim());
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('USSD & PIN Settings Saved!'),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _listenToTransactions() {
    final ref = _dbRef;
    if (ref == null) return;
    ref.onValue.listen((event) {
      final raw = event.snapshot.value;
      if (raw == null || raw is! Map) {
        if (mounted) setState(() => _transactions = []);
        return;
      }
      var loaded = [];
      raw.forEach((key, value) {
        if (value is Map) {
          final item = Map<String, dynamic>.from(value);
          item['key'] = key;
          loaded.add(item);
        }
      });
      loaded.sort((a, b) => (b['timestamp'] ?? 0).compareTo(a['timestamp'] ?? 0));
      if (mounted) setState(() => _transactions = loaded);
    });
  }

  void _detectNetwork(String phone) {
    if (phone.length >= 3) {
      final prefix = phone.substring(0, 3);
      String? detected;
      if (['077', '076', '074'].contains(prefix)) {
        detected = 'Dialog';
      } else if (['071', '070'].contains(prefix)) {
        detected = 'Mobitel';
      } else if (['078', '072'].contains(prefix)) {
        detected = 'Hutch';
      } else if (['075'].contains(prefix)) {
        detected = 'Airtel';
      }
      if (detected != null && detected != _selectedNetwork) {
        setState(() => _selectedNetwork = detected!);
      }
    }
  }

  Color _getNetworkColor(String net) {
    switch (net) {
      case 'Dialog':
        return const Color(0xFFD32F2F);
      case 'Mobitel':
        return const Color(0xFF1565C0);
      case 'Hutch':
        return const Color(0xFFEF6C00);
      case 'Airtel':
        return const Color(0xFFC62828);
      default:
        return Colors.blueGrey;
    }
  }

  String _buildUssdCode(String phone, String amount) {
    final template = _ussdControllers[_selectedNetwork]!.text;
    final pin = _pinControllers[_selectedNetwork]!.text;
    return template
        .replaceAll('{num}', phone)
        .replaceAll('{amt}', amount)
        .replaceAll('{pin}', pin);
  }

  void _clearInputFields() {
    _phoneController.clear();
    _amountController.clear();
    _customerNameController.clear();
    _isCredit = false;
    FocusScope.of(context).unfocus();
  }

  Future<void> _initiateReload({required bool dialUssd}) async {
    final phone = _phoneController.text.trim();
    final amountText = _amountController.text.trim();

    if (phone.length < 9 || amountText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid mobile number and amount'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    final amount = double.tryParse(amountText) ?? 0;
    if (amount <= 0) return;

    final recordData = {
      'phone': phone,
      'network': _selectedNetwork,
      'amount': amount,
      'isCredit': _isCredit,
      'customerName': _isCredit ? _customerNameController.text.trim() : '',
      'settled': false,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };

    if (!dialUssd) {
      await _commitReloadToDatabase(recordData);
      return;
    }

    _pendingReload = recordData;
    _waitingForDialerReturn = true;

    final ussd = _buildUssdCode(phone, amountText);
    final encodedUssd = Uri.encodeComponent(ussd);
    final uri = Uri.parse('tel:$encodedUssd');

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      _waitingForDialerReturn = false;
      if (!mounted) return;
      _showReloadConfirmationDialog();
    }
  }

  void _showReloadConfirmationDialog() {
    final data = _pendingReload;
    if (data == null) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.help_outline, color: _getNetworkColor(data['network']), size: 28),
            const SizedBox(width: 8),
            const Expanded(child: Text('Reload Status?', style: TextStyle(fontWeight: FontWeight.bold))),
          ],
        ),
        content: Text(
          '${data['network']} - ${data['phone']}\nAmount: Rs. ${data['amount'].toStringAsFixed(0)}\n\nDid the reload succeed?',
          style: const TextStyle(fontSize: 16),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              setState(() => _pendingReload = null);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Reload Cancelled - Amount NOT added'),
                  backgroundColor: Colors.orange,
                  duration: Duration(seconds: 2),
                ),
              );
            },
            icon: const Icon(Icons.close, color: Colors.red),
            label: const Text('FAILED (Cancel)', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              final toSave = _pendingReload;
              _pendingReload = null;
              if (toSave != null) {
                await _commitReloadToDatabase(toSave);
              }
            },
            icon: const Icon(Icons.check),
            label: const Text('SUCCESS (Save)'),
          ),
        ],
      ),
    );
  }

  Future<void> _commitReloadToDatabase(Map<String, dynamic> recordData) async {
    final ref = _dbRef;
    if (ref == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Firebase not connected!'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    setState(() => _isLoading = true);
    try {
      final newRef = ref.push();
      await newRef.set(recordData);

      _undoHideTimer?.cancel();
      setState(() {
        _lastSavedKey = newRef.key;
        _lastSavedAmount = (recordData['amount'] as num).toDouble();
        _lastSavedPhone = recordData['phone'];
        _clearInputFields();
      });

      // Auto-hide top UNDO button after 10 seconds
      _undoHideTimer = Timer(const Duration(seconds: 10), () {
        if (mounted) {
          setState(() {
            _lastSavedKey = null;
            _lastSavedAmount = null;
            _lastSavedPhone = null;
          });
        }
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          backgroundColor: const Color(0xFF1B5E20),
          content: Text('Saved Rs. ${_lastSavedAmount!.toStringAsFixed(0)} ($_lastSavedPhone)'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Save Error: $e'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _undoLastReload() async {
    final ref = _dbRef;
    if (_lastSavedKey == null || ref == null) return;
    _undoHideTimer?.cancel();
    final keyToDelete = _lastSavedKey!;
    final amt = _lastSavedAmount ?? 0;
    setState(() {
      _lastSavedKey = null;
      _lastSavedAmount = null;
      _lastSavedPhone = null;
    });
    await ref.child(keyToDelete).remove();
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Undone! Rs. ${amt.toStringAsFixed(0)} removed.'),
        backgroundColor: Colors.redAccent,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _deleteTransaction(String key) async {
    final ref = _dbRef;
    if (ref == null) return;
    await ref.child(key).remove();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Record deleted'),
        backgroundColor: Colors.redAccent,
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _settleCredit(String key) async {
    final ref = _dbRef;
    if (ref == null) return;
    await ref.child(key).update({'settled': true, 'isCredit': false});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Credit Settled & Added to Cash!'),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 2),
      ),
    );
  }

  double get _todayCashTotal {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    double total = 0;
    for (var tx in _transactions) {
      if ((tx['timestamp'] ?? 0) >= startOfDay && tx['isCredit'] != true) {
        total += (tx['amount'] ?? 0).toDouble();
      }
    }
    return total;
  }

  double get _pendingCreditTotal {
    double total = 0;
    for (var tx in _transactions) {
      if (tx['isCredit'] == true && tx['settled'] != true) {
        total += (tx['amount'] ?? 0).toDouble();
      }
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D47A1),
        foregroundColor: Colors.white,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('TecPro Reload', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19)),
            Text('Retailer USSD & Credit Manager', style: TextStyle(fontSize: 11, color: Colors.white70)),
          ],
        ),
        actions: [
          if (_lastSavedKey != null)
            TextButton.icon(
              onPressed: _undoLastReload,
              icon: const Icon(Icons.undo, color: Colors.yellowAccent, size: 20),
              label: const Text('UNDO', style: TextStyle(color: Colors.yellowAccent, fontWeight: FontWeight.bold)),
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _listenToTransactions,
          ),
        ],
      ),
      body: Column(
        children: [
          if (_selectedIndex == 0) _buildSummaryHeader(),
          Expanded(
            child: IndexedStack(
              index: _selectedIndex,
              children: [
                _buildReloadTab(),
                _buildHistoryTab(),
                _buildSettingsTab(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.send_to_mobile), label: 'Reload'),
          NavigationDestination(icon: Icon(Icons.history), label: 'History & Credit'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'USSD Setup'),
        ],
      ),
    );
  }

  Widget _buildSummaryHeader() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: const BoxDecoration(
        color: Color(0xFF0D47A1),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.15),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Today Reloads (Cash)', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(
                    'Rs. ${_todayCashTotal.toStringAsFixed(0)}',
                    style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.shade800.withOpacity(0.85),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Pending Credits', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(
                    'Rs. ${_pendingCreditTotal.toStringAsFixed(0)}',
                    style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReloadTab() {
    final netColor = _getNetworkColor(_selectedNetwork);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: ['Dialog', 'Mobitel', 'Hutch', 'Airtel'].map((net) {
              final isSel = _selectedNetwork == net;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: ChoiceChip(
                    label: Center(child: Text(net, style: TextStyle(fontSize: 12, color: isSel ? Colors.white : Colors.black87, fontWeight: FontWeight.bold))),
                    selected: isSel,
                    selectedColor: _getNetworkColor(net),
                    onSelected: (_) => setState(() => _selectedNetwork = net),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            onChanged: _detectNetwork,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 1.5),
            decoration: InputDecoration(
              labelText: 'Customer Mobile Number',
              hintText: '07XXXXXXXX',
              prefixIcon: Icon(Icons.phone_android, color: netColor),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _amountController,
            keyboardType: TextInputType.number,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              labelText: 'Reload Amount (Rs.)',
              prefixIcon: const Icon(Icons.payments_outlined),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [50, 100, 150, 200, 300, 500, 1000].map((amt) {
              return ActionChip(
                label: Text('Rs. $amt', style: const TextStyle(fontWeight: FontWeight.bold)),
                onPressed: () => setState(() => _amountController.text = amt.toString()),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Card(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: SwitchListTile(
              title: const Text('Mark as Credit', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Customer will pay later'),
              value: _isCredit,
              activeColor: Colors.orange.shade800,
              onChanged: (val) => setState(() => _isCredit = val),
            ),
          ),
          if (_isCredit) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _customerNameController,
              decoration: InputDecoration(
                labelText: 'Customer Name (Optional)',
                prefixIcon: const Icon(Icons.person_outline),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
          const SizedBox(height: 16),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: netColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: _isLoading ? null : () => _initiateReload(dialUssd: true),
            icon: const Icon(Icons.call),
            label: Text(
              'SEND ${_selectedNetwork.toUpperCase()} RELOAD',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: _isLoading ? null : () => _initiateReload(dialUssd: false),
            icon: const Icon(Icons.save_alt),
            label: const Text('Save Record Only (Machine Reload)'),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryTab() {
    if (_transactions.isEmpty) {
      return const Center(child: Text('No reload records yet.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _transactions.length,
      itemBuilder: (context, index) {
        final tx = _transactions[index];
        final isCredit = tx['isCredit'] == true && tx['settled'] != true;
        final dt = DateTime.fromMillisecondsSinceEpoch(tx['timestamp'] ?? 0);
        final timeStr = '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: _getNetworkColor(tx['network'] ?? ''),
              child: Text((tx['network'] ?? 'R')[0], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
            title: Text('${tx['phone']}  •  Rs. ${(tx['amount'] ?? 0).toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(
              isCredit
                  ? 'CREDIT ${tx['customerName'] != '' ? "(${tx['customerName']})" : ""} • $timeStr'
                  : 'PAID • $timeStr',
              style: TextStyle(color: isCredit ? Colors.red : Colors.green.shade700, fontWeight: FontWeight.w600),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isCredit)
                  TextButton(
                    onPressed: () => _settleCredit(tx['key']),
                    child: const Text('SETTLE'),
                  ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                  onPressed: () => _deleteTransaction(tx['key']),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSettingsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Retailer USSD & PIN Configuration', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('Use {num} for Phone, {amt} for Amount, {pin} for PIN', style: TextStyle(fontSize: 12, color: Colors.black54)),
        const SizedBox(height: 12),
        ...['Dialog', 'Mobitel', 'Hutch', 'Airtel'].map((net) {
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$net Retailer', style: TextStyle(fontWeight: FontWeight.bold, color: _getNetworkColor(net))),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _ussdControllers[net],
                    decoration: const InputDecoration(labelText: 'USSD Format', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _pinControllers[net],
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Retailer PIN', border: OutlineInputBorder()),
                  ),
                ],
              ),
            ),
          );
        }),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0D47A1),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          onPressed: _saveUssdSettings,
          icon: const Icon(Icons.save),
          label: const Text('SAVE SETTINGS'),
        ),
      ],
    );
  }
}
