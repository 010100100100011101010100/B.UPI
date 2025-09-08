import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';

class DbService {
  static const String _keyBalance = 'balance_sats';
  static const String _keyRate = 'rate_inr';
  static const String _keyTxs = 'txs_json';

  Future<_Loaded> loadOrDefaults() async {
    final prefs = await SharedPreferences.getInstance();

    final balance = prefs.getInt(_keyBalance) ?? 8000000;
    final rate = prefs.getInt(_keyRate) ?? 5500000;

    final txs = <Tx>[];
    final txsJson = prefs.getString(_keyTxs);
    if (txsJson != null) {
      final arr = (jsonDecode(txsJson) as List).cast<Map<String, dynamic>>();
      for (final m in arr) {
        txs.add(Tx.fromJson(m));
      }
    }

    return _Loaded(balanceSats: balance, rateInr: rate, transactions: txs);
  }

  Future<void> saveAll({
    required int balanceSats,
    required int rateInr,
    required List<Tx> transactions,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyBalance, balanceSats);
    await prefs.setInt(_keyRate, rateInr);
    await prefs.setString(
      _keyTxs,
      jsonEncode(transactions.map((e) => e.toJson()).toList()),
    );
  }
}

class _Loaded {
  final int balanceSats;
  final int rateInr;
  final List<Tx> transactions;
  _Loaded({required this.balanceSats, required this.rateInr, required this.transactions});
}
