import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'services/tesla_ble_service.dart';
import 'screens/admin_screen.dart';

void main() => runApp(const MyTeslaApp());

class MyTeslaApp extends StatelessWidget {
  const MyTeslaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0E0E10),
        colorScheme: const ColorScheme.dark(primary: Color(0xFFE31937)),
      ),
      home: const TeslaDashboard(),
    );
  }
}

class TeslaDashboard extends StatefulWidget {
  const TeslaDashboard({super.key});

  @override
  State<TeslaDashboard> createState() => _TeslaDashboardState();
}

class _TeslaDashboardState extends State<TeslaDashboard> {
  final TeslaBleService _ble = TeslaBleService();
  String _vin = '';
  String _modelName = 'Ma Tesla';
  int _carColorHex = 0xFFB81D24;
  bool _showTrunks = true;
  bool _showChargePort = true;
  bool _isConnected = false;
  String _status = "Déconnecté";

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  Future<void> _loadConfig() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _vin = prefs.getString('vin') ?? '';
      _modelName = _vin.isEmpty ? "Ma Tesla (Configurer)" : "Tesla ${TeslaBleService.decodeModelFromVin(_vin)}";
      _carColorHex = prefs.getInt('carColor') ?? 0xFFB81D24;
      _showTrunks = prefs.getBool('showTrunks') ?? true;
      _showChargePort = prefs.getBool('showChargePort') ?? true;
    });
  }

  Future<void> _openAdmin() async {
    final ok = await _ble.authenticate("Accès à la configuration Admin");
    if (!ok || !mounted) return;
    final updated = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AdminScreen(bleService: _ble)),
    );
    if (updated == true) _loadConfig();
  }

  Future<void> _connect() async {
    if (_vin.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Ajoute ton VIN dans Admin (icône engrenage)")));
      return;
    }
    setState(() => _status = "Recherche Bluetooth...");
    final ok = await _ble.connect(_vin);
    setState(() {
      _isConnected = ok;
      _status = ok ? "Connecté en BLE (Sécurisé)" : "Voiture hors de portée";
    });
  }

  Future<void> _trigger(String code, String label) async {
    try {
      await _ble.openTarget(code);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("$label : commande envoyée")));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Erreur : $e"), backgroundColor: Colors.redAccent));
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = Color(_carColorHex);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_modelName, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(_status, style: TextStyle(fontSize: 12, color: _isConnected ? Colors.greenAccent : Colors.grey)),
          ],
        ),
        actions: [
          IconButton(icon: Icon(_isConnected ? Icons.bluetooth_connected : Icons.bluetooth_searching), onPressed: _connect),
          IconButton(icon: const Icon(Icons.settings), onPressed: _openAdmin),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [accent.withOpacity(0.35), Colors.transparent],
                  radius: 0.75,
                ),
              ),
              child: const ModelViewer(
                src: 'assets/models/tesla.glb',
                alt: "Modèle 3D Tesla",
                cameraControls: true,
                backgroundColor: Colors.transparent,
                shadowIntensity: 1.0,
              ),
            ),
          ),
          Expanded(
            flex: 5,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Color(0xFF18181C),
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: GridView.count(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 2.3,
                children: [
                  _btn("Avant Gauche", Icons.sensor_door_outlined, () => _trigger("FL", "Avant Gauche"), accent),
                  _btn("Avant Droite", Icons.sensor_door_outlined, () => _trigger("FR", "Avant Droite"), accent),
                  _btn("Arrière Gauche", Icons.door_back_door_outlined, () => _trigger("RL", "Arrière Gauche"), accent),
                  _btn("Arrière Droite", Icons.door_back_door_outlined, () => _trigger("RR", "Arrière Droite"), accent),
                  if (_showTrunks) _btn("Coffre Avant", Icons.directions_car_filled, () => _trigger("FRUNK", "Frunk"), accent),
                  if (_showTrunks) _btn("Coffre Arrière", Icons.luggage, () => _trigger("TRUNK", "Coffre"), accent),
                  if (_showChargePort) _btn("Trappe Charge", Icons.ev_station, () => _trigger("CHARGE", "Trappe"), accent),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _btn(String label, IconData icon, VoidCallback onTap, Color accent) {
    return ElevatedButton.icon(
      onPressed: _isConnected ? onTap : null,
      icon: Icon(icon, size: 20, color: _isConnected ? accent : Colors.grey),
      label: Text(label, style: const TextStyle(fontSize: 13)),
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF25252B),
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
