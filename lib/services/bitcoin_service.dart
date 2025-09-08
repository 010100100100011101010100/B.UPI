// lib/services/bitcoin_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart' show kIsWeb;

class BitcoinService {
  // Default base: web -> localhost:3000, mobile emulator -> 10.0.2.2:3000
  final String baseUrl;

  BitcoinService({String? overrideBase})
      : baseUrl = overrideBase ?? (kIsWeb ? 'http://localhost:3000' : 'http://10.0.2.2:3000');

  /// Send Bitcoin to an address using the helper server
  /// Returns transaction details on success
  Future<Map<String, dynamic>?> sendBitcoin({
    required String wif,
    required String toAddress,
    required int amountSats,
    int? feeRate,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/send'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'wif': wif,
              'toAddress': toAddress,
              'amountSats': amountSats,
              if (feeRate != null) 'feeRate': feeRate,
            }),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        final error = response.body.isNotEmpty ? jsonDecode(response.body) : {'error': 'unknown'};
        throw Exception('Bitcoin send failed: ${error['error'] ?? response.statusCode}');
      }
    } catch (e) {
      print('Bitcoin service error: $e');
      return null;
    }
  }

  /// Query balance in sats for a single address (calls server /balance/:address)
  Future<int?> getBalanceSats(String address) async {
    try {
      final resp = await http.get(Uri.parse('$baseUrl/balance/$address')).timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final balance=jsonDecode(resp.body) as Map<String, dynamic>;
        if (balance['ok'] == true && balance['balanceSats'] != null) {
          return (balance['balanceSats'] as num).toInt();
        }
      }
      return null;
    } catch (e) {
      print('getBalanceSats error: $e');
      return null;
    }
  }

  /// Fetch raw UTXOs array for address (from server)
  Future<List<Map<String, dynamic>>?> getUtxos(String address) async {
    try {
      final resp = await http.get(Uri.parse('$baseUrl/utxos/$address')).timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final j = jsonDecode(resp.body) as Map<String, dynamic>;
        if (j['ok'] == true && j['utxos'] != null) {
          return (j['utxos'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      }
      return null;
    } catch (e) {
      print('getUtxos error: $e');
      return null;
    }
  }

  Future<bool> isServerRunning() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/')).timeout(const Duration(seconds: 4));
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
}
