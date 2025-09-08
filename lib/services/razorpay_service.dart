// lib/services/razorpay_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;

class RazorpayService {
  // Point this to your helper server (use emulator host or ngrok for device)
  // For Android emulator: use 10.0.2.2, for iOS simulator: localhost, for device use ngrok/LAN IP.
  final String baseUrl;

  RazorpayService({String? baseUrl})
      : baseUrl = baseUrl ?? 'http://localhost:3001';

  Future<bool> isServerRunning() async {
    try {
      final r = await http.get(Uri.parse(baseUrl + '/'));
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Create a payout. amountPaise is integer paise (₹100 => 10000)
  Future<Map<String, dynamic>?> createPayout({
    required String upiId,
    required int amountPaise,
    String purpose = 'B.UPI Vendor Payment',
  }) async {
    final url = Uri.parse(baseUrl + '/payout');
    final body = jsonEncode({'upiId': upiId, 'amount': amountPaise / 100.0, 'purpose': purpose});
    // Note: server expects INR numeric amount; convert paise->INR for the server
    try {
      final resp = await http.post(url, headers: {'Content-Type': 'application/json'}, body: body).timeout(const Duration(seconds: 12));
      if (resp.statusCode == 200) {
        return jsonDecode(resp.body) as Map<String, dynamic>;
      } else {
        // try parse error body
        final j = resp.body.isNotEmpty ? jsonDecode(resp.body) : null;
        return Future.error(j ?? 'createPayout failed: ${resp.statusCode}');
      }
    } catch (e) {
      return Future.error(e);
    }
  }

  Future<Map<String, dynamic>?> getPayout(String payoutId) async {
    try {
      final url = Uri.parse(baseUrl + '/payout/$payoutId');
      final resp = await http.get(url).timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        return jsonDecode(resp.body) as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      return null;
    }
  }
}
