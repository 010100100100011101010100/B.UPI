// lib/app_state.dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import 'models.dart';
import 'services/bitcoin_service.dart';

class AppState extends ChangeNotifier {
  // constants
  static const int SATS_PER_BTC = 100000000;
  static const double COMMISSION_RATE = 0.03; // 3%
  static const int FIXED_FEE_INR = 10; // ₹10 fixed
  static const int DAILY_LIMIT_INR = 5000; // ₹5,000 per day default

  // persisted fields (mutable)
  int btcBalanceSats = 8000000; // default 0.08 BTC
  int btcInrRate = 5500000; // INR per BTC (example)
  List<Tx> transactions = [];

  // storage keys
  static const String _kBalance = 'balance_sats';
  static const String _kRate = 'rate_inr';
  static const String _kTxs = 'txs_json';

  // timers
  Timer? _rateTimer;
  Timer? _balanceTimer;

  // uuid generator
  final Uuid _uuid = const Uuid();

  // bitcoin helper service (local helper)
  final BitcoinService _btcService = BitcoinService();

  // monitored address (example/testnet)
  String monitoredAddress = 'tb1qs7zk08kt5t297n6t7xykraxgpaexkqfa6tpzxk';

  AppState();

  // load persisted state
  Future<void> load() async {
    final sp = await SharedPreferences.getInstance();
    btcBalanceSats = sp.getInt(_kBalance) ?? btcBalanceSats;
    btcInrRate = sp.getInt(_kRate) ?? btcInrRate;
    final txJson = sp.getString(_kTxs);
    if (txJson != null && txJson.isNotEmpty) {
      try {
        final List<dynamic> arr = jsonDecode(txJson) as List<dynamic>;
        transactions = arr
            .map((e) => Tx.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {
        transactions = [];
      }
    }

    // start background tasks
    startAutoRateFetch();
    // get onchain balance once and start periodic refresh
    await refreshOnchainBalance();
    startAutoBalanceFetch();

    notifyListeners();
  }

  // save
  Future<void> save() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setInt(_kBalance, btcBalanceSats);
    await sp.setInt(_kRate, btcInrRate);
    final txJson = jsonEncode(transactions.map((t) => t.toJson()).toList());
    await sp.setString(_kTxs, txJson);
  }

  // CoinGecko rate fetch
  Future<void> fetchAndUpdateRate() async {
    const url =
        'https://api.coingecko.com/api/v3/simple/price?ids=bitcoin&vs_currencies=inr';
    try {
      final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        final btc = j['bitcoin'] as Map<String, dynamic>?;
        if (btc != null && btc['inr'] != null) {
          final numVal = btc['inr'] as num;
          final newRate = numVal.round();
          if (newRate > 0 && newRate != btcInrRate) {
            btcInrRate = newRate;
            await save();
            notifyListeners();
          }
        }
      }
    } catch (_) {
      // ignore network issues in demo
    }
  }

  void startAutoRateFetch({Duration interval = const Duration(minutes: 1)}) {
    fetchAndUpdateRate();
    _rateTimer?.cancel();
    _rateTimer = Timer.periodic(interval, (_) async => await fetchAndUpdateRate());
  }

  void stopAutoRateFetch() {
    _rateTimer?.cancel();
    _rateTimer = null;
  }

  // ----- On-chain balance integration -----
  /// Ask the bitcoin helper for the current balance (sats) of monitoredAddress
  Future<void> refreshOnchainBalance() async {
    try {
      final sats = await _btcService.getBalanceSats(monitoredAddress);
      if (sats != null) {
        btcBalanceSats = sats;
        await save();
        notifyListeners();
      }
    } catch (_) {
      // ignore for demo
    }
  }

  void startAutoBalanceFetch({Duration interval = const Duration(minutes: 1)}) {
    _balanceTimer?.cancel();
    _balanceTimer = Timer.periodic(interval, (_) => refreshOnchainBalance());
  }

  void stopAutoBalanceFetch() {
    _balanceTimer?.cancel();
    _balanceTimer = null;
  }

  @override
  void dispose() {
    _rateTimer?.cancel();
    _balanceTimer?.cancel();
    super.dispose();
  }

  // helpers
  /// convert INR int to sats (ceil)
  int satsForInr(int inr) {
    final rate = btcInrRate;
    if (rate <= 0) return 0;
    return ((inr * SATS_PER_BTC) + rate - 1) ~/ rate;
  }

  int calculateCommissionInr(int amountInr) {
    final double pct = amountInr * COMMISSION_RATE;
    final int pctRounded = pct.round();
    return pctRounded + FIXED_FEE_INR;
  }

  String formatBTC(int sats) {
    final btc = sats / SATS_PER_BTC;
    var s = btc.toStringAsFixed(8);
    s = s.replaceAll(RegExp(r'\.?0+$'), '');
    return s;
  }

  String nowIso() => DateTime.now().toIso8601String();
  String newId() => _uuid.v4();

  // daily limit check
  bool checkDailyLimits(int newAmountInr) {
    final today = DateTime.now();
    int totalToday = 0;
    for (final tx in transactions) {
      if (tx.type == TxType.payVendor) {
        final dt = DateTime.tryParse(tx.createdAt);
        if (dt != null &&
            dt.year == today.year &&
            dt.month == today.month &&
            dt.day == today.day) {
          totalToday += tx.inrAmount;
        }
      }
    }
    return (totalToday + newAmountInr) <= DAILY_LIMIT_INR;
  }

  // ledger operations
  void deductSats(int sats) {
    btcBalanceSats -= sats;
    if (btcBalanceSats < 0) btcBalanceSats = 0;
    save();
    notifyListeners();
  }

  void addSats(int sats) {
    btcBalanceSats += sats;
    save();
    notifyListeners();
  }

  void addTx(Tx tx) {
    transactions.insert(0, tx);
    save();
    notifyListeners();
  }

  bool updateTx(String txId, Tx updated) {
    final idx = transactions.indexWhere((t) => t.id == txId);
    if (idx == -1) return false;
    transactions[idx] = updated;
    save();
    notifyListeners();
    return true;
  }

  void setRate(int newRate) {
    btcInrRate = newRate;
    save();
    notifyListeners();
  }

  Future<void> clearAll() async {
    final sp = await SharedPreferences.getInstance();
    await sp.remove(_kBalance);
    await sp.remove(_kRate);
    await sp.remove(_kTxs);
    btcBalanceSats = 8000000;
    btcInrRate = 5500000;
    transactions = [];
    notifyListeners();
  }
}
