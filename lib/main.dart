import 'dart:async';
import 'dart:math';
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
      home: const LicenseGateScreen(),
    );
  }
}

class LicenseGateScreen extends StatefulWidget {
  const LicenseGateScreen({super.key});

  @override
  State<LicenseGateScreen> createState() => _LicenseGateScreenState();
}

class _LicenseGateScreenState extends State<LicenseGateScreen> {
  bool _checking = true;
  bool _isActivated = false;
  String _licenseKey = '';
  String _shopName = '';
  String _deviceId = '';

  final _shopController = TextEditingController();
  final _keyController = TextEditingController();
  bool _activating = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _initDeviceAndCheckLicense();
  }

  Future<void> _initDeviceAndCheckLicense() async {
    final prefs = await SharedPreferences.getInstance();
    var devId = prefs.getString('tecpro_device_id');
    if (devId == null || devId.isEmpty) {
      final rnd = Random();
      devId = 'DEV_${DateTime.now().millisecondsSinceEpoch}_${rnd.nextInt(99999)}';
      await prefs.setString('tecpro_device_id', devId);
    }

    final savedKey = prefs.getString('tecpro_license_key') ?? '';
    final savedShop = prefs.getString('tecpro_shop_name') ?? '';

    if (savedKey.isNotEmpty && isFirebaseReady) {
      try {
        final snap = await FirebaseDatabase.instance
            .ref('licenses/$savedKey')
            .get()
            .timeout(const Duration(seconds: 6));
        final val = snap.value;
        if (val == devId) {
          setState(() {
            _deviceId = devId!;
            _licenseKey = savedKey;
            _shopName = savedShop;
            _isActivated = true;
            _checking = false;
          });
          return;
        } else if (val != null && val != true && val != devId) {
          await prefs.remove('tecpro_license_key');
        } else {
          setState(() {
            _deviceId = devId!;
            _licenseKey = savedKey;
            _shopName = savedShop;
            _isActivated = true;
            _checking = false;
          });
          return;
        }
      } catch (_) {
        setState(() {
          _deviceId = devId!;
          _licenseKey = savedKey;
          _shopName = savedShop;
          _isActivated = true;
          _checking = false;
        });
        return;
      }
    }

    setState(() {
      _deviceId = devId!;
      _checking = false;
    });
  }

  Future<void> _activateApp() async {
    final shop = _shopController.text.trim();
    final key = _keyController.text.trim().toUpperCase();

    if (shop.isEmpty || key.isEmpty) {
      setState(() => _errorText = 'Please enter both Shop Name and License Key.');
      return;
    }
    if (!isFirebaseReady) {
      setState(() => _errorText = 'No internet connection. Connect internet to activate.');
      return;
    }

    setState(() {
      _activating = true;
      _errorText = null;
    });

    try {
      final ref = FirebaseDatabase.instance.ref('licenses/$key');
      final snap = await ref.get().timeout(const Duration(seconds: 8));

      if (!snap.exists || snap.value == null || snap.value == false) {
        setState(() {
          _activating = false;
          _errorText = 'Invalid or Disabled License Key!';
        });
        return;
      }

      final currentVal = snap.value.toString();
      if (currentVal != 'true' && currentVal != _deviceId) {
        setState(() {
          _activating = false;
          _errorText = 'This License Key is already used on another phone!';
        });
        return;
      }

      await ref.set(_deviceId);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('tecpro_license_key', key);
      await prefs.setString('tecpro_shop_name', shop);

      setState(() {
        _licenseKey = key;
        _shopName = shop;
        _isActivated = true;
        _activating = false;
      });
    } catch (e) {
      setState(() {
        _activating = false;
        _errorText = 'Activation failed. Check internet and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_isActivated) {
      return PinLockGateScreen(licenseKey: _licenseKey, shopName: _shopName);
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0D47A1),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            elevation: 6,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.verified_user, size: 56, color: Color(0xFF0D47A1)),
                  const SizedBox(height: 12),
                  const Text(
                    'TecPro Reload Activation',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold, color: Color(0xFF0D47A1)),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Enter your Shop Name and License Key to activate this device.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _shopController,
                    decoration: InputDecoration(
                      labelText: 'Shop Name',
                      prefixIcon: const Icon(Icons.store),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _keyController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: 'License Key (e.g. SHOP001)',
                      prefixIcon: const Icon(Icons.vpn_key),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  if (_errorText != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _errorText!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                    ),
                  ],
                  const SizedBox(height: 20),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D47A1),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: _activating ? null : _activateApp,
                    child: _activating
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Text('ACTIVATE APP', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PinLockGateScreen extends StatefulWidget {
  final String licenseKey;
  final String shopName;

  const PinLockGateScreen({
    super.key,
    required this.licenseKey,
    required this.shopName,
  });

  @override
  State<PinLockGateScreen> createState() => _PinLockGateScreenState();
}

class _PinLockGateScreenState extends State<PinLockGateScreen> with WidgetsBindingObserver {
  String? _savedPin;
  bool _loading = true;
  bool _unlocked = false;
  String _enteredPin = '';
  String _firstSetupPin = '';
  bool _confirmingSetup = false;
  String _errorMsg = '';
  bool _ignoreNextResume = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadPin();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _savedPin != null && _unlocked) {
      if (_ignoreNextResume) return;
      setState(() {
        _unlocked = false;
        _enteredPin = '';
        _errorMsg = '';
      });
    }
  }

  Future<void> _loadPin() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _savedPin = prefs.getString('tecpro_app_pin');
      _loading = false;
    });
  }

  Future<void> _onDigitTap(String digit) async {
    if (_enteredPin.length >= 4) return;
    setState(() {
      _enteredPin += digit;
      _errorMsg = '';
    });

    if (_enteredPin.length == 4) {
      await Future.delayed(const Duration(milliseconds: 120));
      if (_savedPin == null) {
        // Creating a new 4-digit PIN
        if (!_confirmingSetup) {
          setState(() {
            _firstSetupPin = _enteredPin;
            _enteredPin = '';
            _confirmingSetup = true;
          });
        } else {
          if (_enteredPin == _firstSetupPin) {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('tecpro_app_pin', _enteredPin);
            setState(() {
              _savedPin = _enteredPin;
              _unlocked = true;
              _enteredPin = '';
              _confirmingSetup = false;
            });
          } else {
            setState(() {
              _enteredPin = '';
              _firstSetupPin = '';
              _confirmingSetup = false;
              _errorMsg = 'PINs did not match. Try again.';
            });
          }
        }
      } else {
        // Verifying existing PIN
        if (_enteredPin == _savedPin) {
          setState(() {
            _unlocked = true;
            _enteredPin = '';
          });
        } else {
          setState(() {
            _enteredPin = '';
            _errorMsg = 'Incorrect PIN!';
          });
        }
      }
    }
  }

  void _onBackspace() {
    if (_enteredPin.isNotEmpty) {
      setState(() {
        _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
        _errorMsg = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_unlocked) {
      return MainHomeScreen(
        licenseKey: widget.licenseKey,
        shopName: widget.shopName,
        onDialerLaunch: (bool launching) {
          _ignoreNextResume = launching;
        },
        onChangePinRequested: () async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove('tecpro_app_pin');
          setState(() {
            _savedPin = null;
            _unlocked = false;
            _enteredPin = '';
            _firstSetupPin = '';
            _confirmingSetup = false;
            _errorMsg = '';
          });
        },
      );
    }

    String titleText;
    String subText;
    if (_savedPin == null) {
      titleText = _confirmingSetup ? 'Confirm 4-Digit PIN' : 'Create 4-Digit App PIN';
      subText = _confirmingSetup
          ? 'Re-enter the same PIN to confirm'
          : 'Set a security PIN to protect your shop account';
    } else {
      titleText = widget.shopName.isNotEmpty ? widget.shopName : 'TecPro Reload';
      subText = 'Enter 4-Digit PIN to Unlock';
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0D47A1),
      body: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lock_outline, size: 54, color: Colors.white),
            const SizedBox(height: 12),
            Text(
              titleText,
              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              subText,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(4, (i) {
                final filled = i < _enteredPin.length;
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled ? Colors.white : Colors.white24,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                );
              }),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 22,
              child: Text(
                _errorMsg,
                style: const TextStyle(color: Colors.yellowAccent, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 16),
            _buildKeypad(),
          ],
        ),
      ),
    );
  }

  Widget _buildKeypad() {
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['', '0', 'DEL'],
    ];

    return Column(
      children: rows.map((row) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: row.map((key) {
              if (key.isEmpty) {
                return const SizedBox(width: 84, height: 64);
              }
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(36),
                  onTap: () {
                    if (key == 'DEL') {
                      _onBackspace();
                    } else {
                      _onDigitTap(key);
                    }
                  },
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.15),
                    ),
                    alignment: Alignment.center,
                    child: key == 'DEL'
                        ? const Icon(Icons.backspace_outlined, color: Colors.white, size: 24)
                        : Text(
                            key,
                            style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                          ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }
}

class MainHomeScreen extends StatefulWidget {
  final String licenseKey;
  final String shopName;
  final ValueChanged<bool> onDialerLaunch;
  final VoidCallback onChangePinRequested;

  const MainHomeScreen({
    super.key,
    required this.licenseKey,
    required this.shopName,
    required this.onDialerLaunch,
    required this.onChangePinRequested,
  });

  @override
  State<MainHomeScreen> createState() => _MainHomeScreenState();
}

class _MainHomeScreenState extends State<MainHomeScreen> with WidgetsBindingObserver {
  int _selectedIndex = 0;

  final _phoneController = TextEditingController();
  final _amountController = TextEditingController();
  final _customerNameController = TextEditingController();
  final ScrollController _reloadScrollController = ScrollController();

  String _selectedNetwork = 'Dialog';
  bool _isCredit = false;
  bool _isLoading = false;

  Map<String, dynamic>? _pendingReload;
  bool _waitingForDialerReturn = false;

  String? _lastSavedKey;
  double? _lastSavedAmount;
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

  DatabaseReference? get _dbRef => isFirebaseReady
      ? FirebaseDatabase.instance.ref('reloads/${widget.licenseKey}')
      : null;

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
    _reloadScrollController.dispose();
    super.dispose();
  }

  void _showNoticePopup({
    required String title,
    required String message,
    required IconData icon,
    required Color color,
  }) {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        contentPadding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: color.withOpacity(0.15),
              child: Icon(icon, color: color, size: 32),
            ),
            const SizedBox(height: 12),
            Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15)),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () {
                  if (Navigator.of(ctx).canPop()) Navigator.of(ctx).pop();
                },
                child: const Text('OK', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _waitingForDialerReturn && _pendingReload != null) {
      _waitingForDialerReturn = false;
      widget.onDialerLaunch(false);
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
    _showNoticePopup(
      title: 'Settings Saved',
      message: 'USSD & PIN settings updated successfully.',
      icon: Icons.check_circle,
      color: Colors.green,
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

  void _clearInputFieldsAndResetScroll() {
    _phoneController.clear();
    _amountController.clear();
    _customerNameController.clear();
    _isCredit = false;
    FocusManager.instance.primaryFocus?.unfocus();
    if (_reloadScrollController.hasClients) {
      _reloadScrollController.jumpTo(0.0);
    }
  }

  Future<void> _initiateReload({required bool dialUssd}) async {
    final phone = _phoneController.text.trim();
    final amountText = _amountController.text.trim();

    if (phone.length < 9 || amountText.isEmpty) {
      _showNoticePopup(
        title: 'Invalid Input',
        message: 'Please enter a valid mobile number and amount.',
        icon: Icons.error_outline,
        color: Colors.red,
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
      _pendingReload = recordData;
      _showReloadConfirmationDialog();
      return;
    }

    _pendingReload = recordData;
    _waitingForDialerReturn = true;
    widget.onDialerLaunch(true);

    final ussd = _buildUssdCode(phone, amountText);
    final encodedUssd = Uri.encodeComponent(ussd);
    final uri = Uri.parse('tel:$encodedUssd');

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      _waitingForDialerReturn = false;
      widget.onDialerLaunch(false);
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
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Row(
            children: [
              Icon(Icons.help_outline, color: _getNetworkColor(data['network']), size: 28),
              const SizedBox(width: 8),
              const Expanded(child: Text('Reload Success?', style: TextStyle(fontWeight: FontWeight.bold))),
            ],
          ),
          content: Text(
            '${data['network']}  •  ${data['phone']}\nAmount: Rs. ${data['amount'].toStringAsFixed(0)}\n\nDid the reload succeed?',
            style: const TextStyle(fontSize: 16),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          actions: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red, width: 1.5),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () {
                      setState(() {
                        _pendingReload = null;
                        _clearInputFieldsAndResetScroll();
                      });
                      Navigator.of(ctx).pop();
                    },
                    child: const Text('NO', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      final toSave = _pendingReload;
                      _pendingReload = null;
                      if (toSave != null) {
                        await _commitReloadToDatabase(toSave);
                      }
                    },
                    child: const Text('OK', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _commitReloadToDatabase(Map<String, dynamic> recordData) async {
    final ref = _dbRef;
    if (ref == null) {
      _showNoticePopup(
        title: 'Connection Error',
        message: 'Firebase is not connected!',
        icon: Icons.wifi_off,
        color: Colors.red,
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
        _clearInputFieldsAndResetScroll();
      });

      _undoHideTimer = Timer(const Duration(seconds: 10), () {
        if (mounted) {
          setState(() {
            _lastSavedKey = null;
            _lastSavedAmount = null;
          });
        }
      });
    } catch (e) {
      _showNoticePopup(
        title: 'Save Error',
        message: '$e',
        icon: Icons.error,
        color: Colors.red,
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
    });
    await ref.child(keyToDelete).remove();
    _showNoticePopup(
      title: 'Undone!',
      message: 'Rs. ${amt.toStringAsFixed(0)} removed.',
      icon: Icons.undo,
      color: Colors.redAccent,
    );
  }

  void _confirmDeleteDialog(Map<String, dynamic> tx) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.delete_forever, color: Colors.red, size: 28),
            SizedBox(width: 8),
            Text('Delete Record?', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          '${tx['network']}  •  ${tx['phone']}\nAmount: Rs. ${(tx['amount'] ?? 0).toStringAsFixed(0)}\n\nDo you want to delete this record?',
          style: const TextStyle(fontSize: 15),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('NO', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () async {
                    Navigator.of(ctx).pop();
                    final ref = _dbRef;
                    if (ref != null && tx['key'] != null) {
                      await ref.child(tx['key']).remove();
                    }
                  },
                  child: const Text('DELETE', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _settleCredit(String key) async {
    final ref = _dbRef;
    if (ref == null) return;
    await ref.child(key).update({'settled': true, 'isCredit': false});
    _showNoticePopup(
      title: 'Credit Settled!',
      message: 'Amount added to Today Cash.',
      icon: Icons.paid,
      color: Colors.green,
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
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D47A1),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.shopName.isNotEmpty ? widget.shopName : 'TecPro Reload',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
            ),
            Text(
              'TecPro Reload • ID: ${widget.licenseKey}',
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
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
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SingleChildScrollView(
      controller: _reloadScrollController,
      padding: EdgeInsets.fromLTRB(16, 14, 16, bottomInset + 20),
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
          const SizedBox(height: 12),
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
          const SizedBox(height: 6),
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
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [50, 100, 150, 200, 300, 500, 1000].map((amt) {
              return ActionChip(
                label: Text('Rs. $amt', style: const TextStyle(fontWeight: FontWeight.bold)),
                onPressed: () => setState(() => _amountController.text = amt.toString()),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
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
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: _isLoading ? null : () => _initiateReload(dialUssd: true),
            icon: const Icon(Icons.call),
            label: Text(
              'SEND ${_selectedNetwork.toUpperCase()} RELOAD',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 13),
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
            onLongPress: () => _confirmDeleteDialog(Map<String, dynamic>.from(tx)),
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
            trailing: isCredit
                ? TextButton(
                    onPressed: () => _settleCredit(tx['key']),
                    child: const Text('SETTLE'),
                  )
                : null,
          ),
        );
      },
    );
  }

  Widget _buildSettingsTab() {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset + 20),
      children: [
        Card(
          color: const Color(0xFFE3F2FD),
          margin: const EdgeInsets.only(bottom: 14),
          child: ListTile(
            leading: const Icon(Icons.lock_reset, color: Color(0xFF0D47A1)),
            title: const Text('App Security PIN', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('Change your 4-digit unlock PIN'),
            trailing: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0D47A1),
                foregroundColor: Colors.white,
              ),
              onPressed: widget.onChangePinRequested,
              child: const Text('CHANGE PIN'),
            ),
          ),
        ),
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
