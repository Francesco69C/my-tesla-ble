import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/tesla_ble_service.dart';

class AdminScreen extends StatefulWidget {
  final TeslaBleService bleService;
  const AdminScreen({super.key, required this.bleService});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final TextEditingController _vinCtrl = TextEditingController();
  String _detectedModel = "Tesla";
  int _selectedColorHex = 0xFFE31937;
  bool _showTrunks = true;
  bool _showChargePort = true;

  final Map<String, int> _teslaColors = {
    "Rouge Ultra": 0xFFB81D24,
    "Blanc Nacré": 0xFFF2F2F2,
    "Gris Quicksilver": 0xFF8C9298,
    "Noir Uni": 0xFF1A1A1D,
    "Bleu Outremer": 0xFF1E3A8A,
    "Gris Stealth": 0xFF3E424B,
  };

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _vinCtrl.text = prefs.getString('vin') ?? '';
      _detectedModel = TeslaBleService.decodeModelFromVin(_vinCtrl.text);
      _selectedColorHex = prefs.getInt('carColor') ?? 0xFFB81D24;
      _showTrunks = prefs.getBool('showTrunks') ?? true;
      _showChargePort = prefs.getBool('showChargePort') ?? true;
    });
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('vin', _vinCtrl.text.trim().toUpperCase());
    await prefs.setInt('carColor', _selectedColorHex);
    await prefs.setBool('showTrunks', _showTrunks);
    await prefs.setBool('showChargePort', _showChargePort);
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  Future<void> _startNfcPairing() async {
    try {
      await widget.bleService.pairNewKey();
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text("Pose ta carte NFC"),
          content: const Text("Pose ta carte-clé Tesla sur la console centrale pour valider l'ajout de ton iPhone."),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text("C'est fait"))],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Erreur : $e")));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Configuration Admin")),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text("VÉHICULE (DÉTECTION AUTO)", style: TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 8),
          TextField(
            controller: _vinCtrl,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: "Numéro VIN (17 caractères)",
              border: const OutlineInputBorder(),
              suffixText: _detectedModel,
            ),
            onChanged: (val) => setState(() => _detectedModel = TeslaBleService.decodeModelFromVin(val)),
          ),
          const SizedBox(height: 24),
          const Text("COULEUR DU VÉHICULE 3D", style: TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: _teslaColors.entries.map((entry) {
              final selected = _selectedColorHex == entry.value;
              return GestureDetector(
                onTap: () => setState(() => _selectedColorHex = entry.value),
                child: Column(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Color(entry.value),
                        shape: BoxShape.circle,
                        border: Border.all(color: selected ? Colors.white : Colors.white24, width: selected ? 3 : 1),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(entry.key, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                  ],
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),
          const Text("MODULES ACTIFS", style: TextStyle(color: Colors.grey, fontSize: 12)),
          SwitchListTile(
            title: const Text("Afficher Coffre Avant & Arrière"),
            value: _showTrunks,
            onChanged: (v) => setState(() => _showTrunks = v),
          ),
          SwitchListTile(
            title: const Text("Afficher Trappe de charge"),
            value: _showChargePort,
            onChanged: (v) => setState(() => _showChargePort = v),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: _startNfcPairing,
            icon: const Icon(Icons.nfc),
            label: const Text("Appairer cette Tesla avec ma carte NFC"),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _saveSettings,
            style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
            child: const Text("Enregistrer la configuration"),
          ),
        ],
      ),
    );
  }
}
