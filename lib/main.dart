import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const String kFirebaseBaseUrl =
    'https://tecprorealod-default-rtdb.asia-southeast1.firebasedatabase.app';

void main() {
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
        scaffoldBackgroundColor: const Color(0xFFF3F6FA),
      ),
      home: const ReloadHomeScreen(),
    );
  }
}

class ReloadTransaction {
  final String id;
  final String phone;
  final String network;
  final double amount;
  final String paymentType; // Cash or Credit
  final String customerName;
  final String date;
  final String time;

  ReloadTransaction({
    required this.id,
    required this.phone,
    required this.network,
    required this.amount,
    required this.paymentType,
    required this.customerName,
    required this.date,
    required this.time,
  });
}

class ReloadHomeScreen extends StatefulWidget {
  const ReloadHomeScreen({super.key});

  @override
  State<ReloadHomeScreen> createState() => _ReloadHomeScreenState();
}

class _ReloadHomeScreenState extends State<ReloadHomeScreen> {
  int _currentTab = 0; // 0: Reload, 1: History & Credits, 2: USSD Settings
  final _phoneController = TextEditingController();
  final _amountController = TextEditingController();
  final _customerController = TextEditingController();

  String _selectedNetwork = 'Dialog';
  String _paymentType = 'Cash'; // Cash or Credit
  bool _isSending = false;
  bool _isLoadingHistory = false;

  // USSD Templates ({num}, {amt}, {pin})
  final _dialogUssdCtrl = TextEditingController(text: '*123*{num}*{amt}*{pin}#');
  final _dialogPinCtrl = TextEditingController(text: '1234');
  final _mobitelUssdCtrl = TextEditingController(text: '*102*{num}*{amt}*{pin}#');
  final _mobitelPinCtrl = TextEditingController(text: '1234');
  final _hutchUssdCtrl = TextEditingController(text: '*344*{num}*{amt}*{pin}#');
  final _hutchPinCtrl = TextEditingController(text: '1234');
  final _airtelUssdCtrl = TextEditingController(text: '*555*{num}*{amt}*{pin}#');
  final _airtelPinCtrl = TextEditingController(text: '1234');

  List<ReloadTransaction> _transactions = [];

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _fetchTransactions();
    _phoneController.addListener(_autoDetectNetwork);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _amountController.dispose();
    _customerController.dispose();
    _dialogUssdCtrl.dispose();
    _dialogPinCtrl.dispose();
    _mobitelUssdCtrl.dispose();
    _mobitelPinCtrl.dispose();
    _hutchUssdCtrl.dispose();
    _hutchPinCtrl.dispose();
    _airtelUssdCtrl.dispose();
    _airtelPinCtrl.dispose();
    super.dispose();
  }

  void _autoDetectNetwork() {
    final p = _phoneController.text.trim();
    if (p.length >= 3) {
      final prefix = p.substring(0, 3);
      String? detected;
      if (prefix == '077' || prefix == '076' || prefix == '074') {
        detected = 'Dialog';
      } else if (prefix == '071' || prefix == '070') {
        detected = 'Mobitel';
      } else if (prefix == '078' || prefix == '072') {
        detected = 'Hutch';
      } else if (prefix == '075') {
        detected = 'Airtel';
      }
      if (detected != null && detected != _selectedNetwork) {
        setState(() => _selectedNetwork = detected!);
      }
    }
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _dialogUssdCtrl.text = prefs.getString('dialog_ussd') ?? '*123*{num}*{amt}*{pin}#';
      _dialogPinCtrl.text = prefs.getString('dialog_pin') ?? '1234';
      _mobitelUssdCtrl.text = prefs.getString('mobitel_ussd') ?? '*102*{num}*{amt}*{pin}#';
      _mobitelPinCtrl.text = prefs.getString('mobitel_pin') ?? '1234';
      _hutchUssdCtrl.text = prefs.getString('hutch_ussd') ?? '*344*{num}*{amt}*{pin}#';
      _hutchPinCtrl.text = prefs.getString('hutch_pin') ?? '1234';
      _airtelUssdCtrl.text = prefs.getString('airtel_ussd') ?? '*555*{num}*{amt}*{pin}#';
      _airtelPinCtrl.text = prefs.getString('airtel_pin') ?? '1234';
    });
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('dialog_ussd', _dialogUssdCtrl.text.trim());
    await prefs.setString('dialog_pin', _dialogPinCtrl.text.trim());
    await prefs.setString('mobitel_ussd', _mobitelUssdCtrl.text.trim());
    await prefs.setString('mobitel_pin', _mobitelPinCtrl.text.trim());
    await prefs.setString('hutch_ussd', _hutchUssdCtrl.text.trim());
    await prefs.setString('hutch_pin', _hutchPinCtrl.text.trim());
    await prefs.setString('airtel_ussd', _airtelUssdCtrl.text.trim());
    await prefs.setString('airtel_pin', _airtelPinCtrl.text.trim());

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('USSD & PIN Settings Saved!'), backgroundColor: Colors.green),
      );
    }
  }

  String _buildUssdCode(String phone, String amount) {
    String template;
    String pin;
    switch (_selectedNetwork) {
      case 'Mobitel':
        template = _mobitelUssdCtrl.text.trim();
        pin = _mobitelPinCtrl.text.trim();
        break;
      case 'Hutch':
        template = _hutchUssdCtrl.text.trim();
        pin = _hutchPinCtrl.text.trim();
        break;
      case 'Airtel':
        template = _airtelUssdCtrl.text.trim();
        pin = _airtelPinCtrl.text.trim();
        break;
      default:
        template = _dialogUssdCtrl.text.trim();
        pin = _dialogPinCtrl.text.trim();
    }
    return template
        .replaceAll('{num}', phone)
        .replaceAll('{amt}', amount)
        .replaceAll('{pin}', pin);
  }

  Future<void> _sendReload({bool dialUssd = true}) async {
    final phone = _phoneController.text.trim();
    final amountStr = _amountController.text.trim();
    final amount = double.tryParse(amountStr) ?? 0;

    if (phone.length < 9 || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid mobile number and amount.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSending = true);

    final ussd = _buildUssdCode(phone, amountStr);
    final now = DateTime.now();
    final dateStr = DateFormat('yyyy-MM-dd').format(now);
    final timeStr = DateFormat('hh:mm a').format(now);

    try {
      await http.post(
        Uri.parse('$kFirebaseBaseUrl/reloads.json'),
        body: jsonEncode({
          'phone': phone,
          'network': _selectedNetwork,
          'amount': amount,
          'payment_type': _paymentType,
          'customer_name': _customerController.text.trim().isEmpty ? 'Walk-in' : _customerController.text.trim(),
          'date': dateStr,
          'time': timeStr,
          'timestamp': now.millisecondsSinceEpoch,
        }),
      );
      _fetchTransactions();
    } catch (_) {}

    if (dialUssd) {
      final encodedUssd = Uri.encodeComponent(ussd);
      final telUri = Uri.parse('tel:$encodedUssd');

      if (await canLaunchUrl(telUri)) {
        await launchUrl(telUri);
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('USSD Code: $ussd')),
        );
      }
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Record Saved!'), backgroundColor: Colors.green),
      );
    }

    setState(() {
      _isSending = false;
      _phoneController.clear();
      _amountController.clear();
      _customerController.clear();
      _paymentType = 'Cash';
    });
  }

  Future<void> _fetchTransactions() async {
    setState(() => _isLoadingHistory = true);
    try {
      final res = await http.get(Uri.parse('$kFirebaseBaseUrl/reloads.json'));
      if (res.statusCode == 200 && res.body != 'null') {
        final map = Map<String, dynamic>.from(jsonDecode(res.body));
        final loaded = <ReloadTransaction>[];
        map.forEach((key, val) {
          if (val is Map) {
            final v = Map<String, dynamic>.from(val);
            loaded.add(ReloadTransaction(
              id: key,
              phone: v['phone']?.toString() ?? '',
              network: v['network']?.toString() ?? 'Dialog',
              amount: double.tryParse(v['amount']?.toString() ?? '0') ?? 0,
              paymentType: v['payment_type']?.toString() ?? 'Cash',
              customerName: v['customer_name']?.toString() ?? 'Walk-in',
              date: v['date']?.toString() ?? '',
              time: v['time']?.toString() ?? '',
            ));
          }
        });
        loaded.sort((a, b) => b.id.compareTo(a.id));
        if (mounted) {
          setState(() {
            _transactions = loaded;
            _isLoadingHistory = false;
          });
        }
      } else {
        if (mounted) setState(() => _isLoadingHistory = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingHistory = false);
    }
  }

  Future<void> _markCreditPaid(ReloadTransaction tx) async {
    try {
      await http.patch(
        Uri.parse('$kFirebaseBaseUrl/reloads/${tx.id}.json'),
        body: jsonEncode({'payment_type': 'Cash'}),
      );
      _fetchTransactions();
    } catch (_) {}
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.bolt, color: Color(0xFF0D47A1)),
            SizedBox(width: 8),
            Text('About TecPro Reload', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Retailer USSD Reload & Credit Management System', style: TextStyle(color: Colors.black87)),
            SizedBox(height: 12),
            Divider(),
            SizedBox(height: 8),
            Text('Version: 1.0.0', style: TextStyle(fontSize: 13, color: Colors.grey)),
            SizedBox(height: 12),
            Text('Developed By:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0D47A1))),
            SizedBox(height: 4),
            Text('Aruna Ruwandipa', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            SizedBox(height: 4),
            SelectableText(
              'arunaruwandeepamarambage@gmail.com',
              style: TextStyle(fontSize: 13, color: Colors.blueGrey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('CLOSE', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Color _networkColor(String net) {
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
        return const Color(0xFF0D47A1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final todayTotal = _transactions
        .where((t) => t.date == todayStr)
        .fold<double>(0, (sum, item) => sum + item.amount);
    final totalCredit = _transactions
        .where((t) => t.paymentType == 'Credit')
        .fold<double>(0, (sum, item) => sum + item.amount);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A2540),
        foregroundColor: Colors.white,
        title: const Text('TecPro Reload', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Data',
            onPressed: _fetchTransactions,
          ),
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: 'About',
            onPressed: _showAboutDialog,
          ),
        ],
      ),
      body: _currentTab == 0
          ? _buildReloadTab(todayTotal, totalCredit)
          : (_currentTab == 1 ? _buildHistoryTab(todayTotal, totalCredit) : _buildSettingsTab()),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentTab,
        onDestinationSelected: (idx) => setState(() => _currentTab = idx),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.send_to_mobile), label: 'Reload'),
          NavigationDestination(icon: Icon(Icons.receipt_long), label: 'History & Credit'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'USSD Setup'),
        ],
      ),
    );
  }

  Widget _buildReloadTab(double todayTotal, double totalCredit) {
    final quickAmounts = ['50', '100', '200', '350', '500', '1000'];
    final networks = ['Dialog', 'Mobitel', 'Hutch', 'Airtel'];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _statBox('Today Reloads', 'Rs. ${todayTotal.toStringAsFixed(0)}', const Color(0xFF0D47A1)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _statBox('Pending Credits', 'Rs. ${totalCredit.toStringAsFixed(0)}', const Color(0xFFC62828)),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Text('Select Network', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 8),
          Row(
            children: networks.map((net) {
              final selected = _selectedNetwork == net;
              final col = _networkColor(net);
              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _selectedNetwork = net),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: selected ? col : Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: col, width: 1.5),
                    ),
                    child: Text(
                      net,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: selected ? Colors.white : col,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 1.2),
            decoration: InputDecoration(
              labelText: 'Customer Mobile Number',
              hintText: '07XXXXXXXX',
              prefixIcon: const Icon(Icons.phone_android),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _amountController,
            keyboardType: TextInputType.number,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              labelText: 'Reload Amount (Rs.)',
              prefixIcon: const Icon(Icons.payments_outlined),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: quickAmounts.map((amt) {
              return ActionChip(
                label: Text('Rs. $amt', style: const TextStyle(fontWeight: FontWeight.bold)),
                onPressed: () => setState(() => _amountController.text = amt),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: RadioListTile<String>(
                  title: const Text('Cash', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  value: 'Cash',
                  groupValue: _paymentType,
                  onChanged: (v) => setState(() => _paymentType = v!),
                ),
              ),
              Expanded(
                child: RadioListTile<String>(
                  title: const Text('Credit', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.red)),
                  value: 'Credit',
                  groupValue: _paymentType,
                  onChanged: (v) => setState(() => _paymentType = v!),
                ),
              ),
            ],
          ),
          if (_paymentType == 'Credit') ...[
            TextField(
              controller: _customerController,
              decoration: InputDecoration(
                labelText: 'Customer Name',
                prefixIcon: const Icon(Icons.person),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 14),
          ],
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _networkColor(_selectedNetwork),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.send),
              label: Text(
                _isSending ? 'DIALING...' : 'SEND ${_selectedNetwork.toUpperCase()} RELOAD',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              onPressed: _isSending ? null : () => _sendReload(dialUssd: true),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.save_alt),
              label: const Text('Save Record Only (Machine Reload)'),
              onPressed: _isSending ? null : () => _sendReload(dialUssd: false),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statBox(String label, String val, Color col) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: col,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(height: 4),
          Text(val, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildHistoryTab(double todayTotal, double totalCredit) {
    return _isLoadingHistory
        ? const Center(child: CircularProgressIndicator())
        : _transactions.isEmpty
            ? const Center(child: Text('No reload records yet.'))
            : ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: _transactions.length,
                itemBuilder: (ctx, i) {
                  final tx = _transactions[i];
                  final isCredit = tx.paymentType == 'Credit';
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: _networkColor(tx.network),
                        child: Text(tx.network[0], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                      title: Text('${tx.phone}  •  Rs. ${tx.amount.toStringAsFixed(0)}',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${tx.network} | ${tx.date} ${tx.time}\n${isCredit ? "Credit: ${tx.customerName}" : "Paid (Cash)"}'),
                      isThreeLine: true,
                      trailing: isCredit
                          ? ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                              onPressed: () => _markCreditPaid(tx),
                              child: const Text('Settle'),
                            )
                          : const Icon(Icons.check_circle, color: Colors.green),
                    ),
                  );
                },
              );
  }

  Widget _buildSettingsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Retailer USSD Codes & PIN Setup',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0A2540)),
          ),
          const SizedBox(height: 4),
          const Text(
            'Use {num} for Phone, {amt} for Amount, {pin} for Retailer PIN.',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 16),
          _networkConfigCard('Dialog Retailer', _dialogUssdCtrl, _dialogPinCtrl),
          _networkConfigCard('Mobitel Retailer', _mobitelUssdCtrl, _mobitelPinCtrl),
          _networkConfigCard('Hutch Retailer', _hutchUssdCtrl, _hutchPinCtrl),
          _networkConfigCard('Airtel Retailer', _airtelUssdCtrl, _airtelPinCtrl),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D47A1), foregroundColor: Colors.white),
              icon: const Icon(Icons.save),
              label: const Text('SAVE SETTINGS'),
              onPressed: _saveSettings,
            ),
          ),
          const SizedBox(height: 24),
          Card(
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.info_outline, color: Color(0xFF0D47A1), size: 20),
                      SizedBox(width: 8),
                      Text('About', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF0A2540))),
                    ],
                  ),
                  const Divider(height: 20),
                  const Text('TecPro Reload v1.0.0', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 6),
                  const Text('Developer: Aruna Ruwandipa', style: TextStyle(fontSize: 13, color: Colors.black87)),
                  const SizedBox(height: 2),
                  const SelectableText(
                    'Email: arunaruwandeepamarambage@gmail.com',
                    style: TextStyle(fontSize: 13, color: Colors.blueGrey),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _networkConfigCard(String title, TextEditingController ussdCtrl, TextEditingController pinCtrl) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: ussdCtrl,
                    decoration: const InputDecoration(labelText: 'USSD Format', border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 1,
                  child: TextField(
                    controller: pinCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'PIN', border: OutlineInputBorder()),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
