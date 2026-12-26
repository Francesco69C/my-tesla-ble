import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

class TeslaBleService {
  static final Guid serviceUuid = Guid("00000211-b2d1-43f0-9b88-960cebf8b91e");
  static final Guid txCharUuid  = Guid("00000212-b2d1-43f0-9b88-960cebf8b91e");
  static final Guid rxCharUuid  = Guid("00000213-b2d1-43f0-9b88-960cebf8b91e");

  static const MethodChannel _crypto = MethodChannel('com.mytesla/crypto');
  final LocalAuthentication _auth = LocalAuthentication();
  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.unlocked_this_device),
  );

  BluetoothCharacteristic? _txChar;

  static String decodeModelFromVin(String vin) {
    final clean = vin.trim().toUpperCase();
    if (clean.length < 4) return "Tesla (VIN incomplet)";
    switch (clean[3]) {
      case '3': return "Model 3";
      case 'Y': return "Model Y";
      case 'S': return "Model S";
      case 'X': return "Model X";
      case 'C': return "Cybertruck";
      default:  return "Tesla";
    }
  }

  String computeBleLocalName(String vin) {
    final digest = sha1.convert(utf8.encode(vin.trim().toUpperCase()));
    return 'S${digest.toString().substring(0, 16).toLowerCase()}C';
  }

  Future<bool> authenticate(String reason) async {
    final canCheck = await _auth.canCheckBiometrics;
    if (!canCheck) return false;
    return await _auth.authenticate(
      localizedReason: reason,
      options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
    );
  }

  Future<bool> connect(String vin) async {
    if (vin.length < 17) return false;
    final targetName = computeBleLocalName(vin);
    await FlutterBluePlus.startScan(timeout: const Duration(seconds: 8));

    BluetoothDevice? found;
    await for (final results in FlutterBluePlus.scanResults) {
      for (final r in results) {
        if (r.device.platformName == targetName) {
          found = r.device;
          break;
        }
      }
      if (found != null) break;
    }
    await FlutterBluePlus.stopScan();
    if (found == null) return false;

    await found.connect(autoConnect: false);
    final services = await found.discoverServices();
    for (final s in services) {
      if (s.uuid == serviceUuid) {
        for (final c in s.characteristics) {
          if (c.uuid == txCharUuid) _txChar = c;
          if (c.uuid == rxCharUuid) await c.setNotifyValue(true);
        }
      }
    }
    return _txChar != null;
  }

  Future<void> pairNewKey() async {
    if (_txChar == null) throw Exception("Connecte-toi d'abord à ta Tesla");
    String? pem = await _storage.read(key: 'tesla_privkey');
    if (pem == null) {
      pem = await _crypto.invokeMethod('generateKey');
      await _storage.write(key: 'tesla_privkey', value: pem);
    }
    final Uint8List payload = await _crypto.invokeMethod('buildAddKey', {'privateKey': pem});
    await _sendFramed(payload);
  }

  Future<void> openTarget(String target) async {
    if (_txChar == null) throw Exception("Voiture non connectée");
    final ok = await authenticate("Confirme avec Face ID pour ouvrir");
    if (!ok) throw Exception("Face ID refusé");

    final Uint8List payload = await _crypto.invokeMethod('buildClosure', {'target': target});
    await _sendFramed(payload);
  }

  Future<void> _sendFramed(Uint8List payload) async {
    final framed = BytesBuilder()
      ..addByte((payload.length >> 8) & 0xFF)
      ..addByte(payload.length & 0xFF)
      ..add(payload);
    final data = framed.toBytes();
    for (int i = 0; i < data.length; i += 20) {
      final end = (i + 20 < data.length) ? i + 20 : data.length;
      await _txChar!.write(data.sublist(i, end), withoutResponse: false);
    }
  }
}
