// lib/pages/home_page.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'scan_page.dart';
import '../app_state.dart';
import '../models.dart';
import '../services/razorpay_service.dart';
import '../services/bitcoin_service.dart';

/// Demo constants (single-user)
/// Set your helper URL here for local dev
const String kHelperBaseUrl = 'http://localhost:3000';

/// true for testnet BTC addresses (tb1 / m / n / 2...), false for mainnet
const bool kUseBitcoinTestnet = true;

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _uuid = const Uuid();
  static const demoPasscode = '1234';

  final _razorpay = RazorpayService();
  final _bitcoin = BitcoinService();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final theme = Theme.of(context);
    final screenSize = MediaQuery.of(context).size;
    final isMobile = screenSize.width < 600;
    final isTablet = screenSize.width >= 600 && screenSize.width < 1200;

    return Scaffold(
      backgroundColor: theme.colorScheme.background,
      body: CustomScrollView(
        slivers: [
          // ------- HEADER (overflow-safe) -------
          SliverAppBar(
            expandedHeight: isMobile ? 186 : (isTablet ? 206 : 226),
            floating: false,
            pinned: true,
            backgroundColor: theme.colorScheme.primary,
            flexibleSpace: LayoutBuilder(
              builder: (ctx, constraints) {
                return Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFF7931A), Color(0xFFFFB84D)],
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Stack(
                      children: [
                        // Anchor content to bottom to avoid Column overflow
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 8,
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: isMobile ? 8 : 12,
                            ),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 900),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              'B.UPI',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: (isMobile
                                                      ? theme.textTheme.headlineMedium
                                                      : theme.textTheme.headlineLarge)
                                                  ?.copyWith(
                                                color: Colors.white,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            SizedBox(height: isMobile ? 2 : 4),
                                            Text(
                                              'Bitcoin UPI Payments',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: (isMobile
                                                      ? theme.textTheme.bodyMedium
                                                      : theme.textTheme.bodyLarge)
                                                  ?.copyWith(
                                                color: Colors.white.withOpacity(0.9),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: EdgeInsets.all(isMobile ? 6 : 8),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.2),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Icon(
                                          Icons.account_balance_wallet,
                                          color: Colors.white,
                                          size: isMobile ? 20 : 28,
                                        ),
                                      ),
                                    ],
                                  ),
                                  SizedBox(height: isMobile ? 8 : 10),
                                  // Balance Card
                                  Center(
                                    child: Container(
                                      width: double.infinity,
                                      constraints:
                                          BoxConstraints(maxWidth: isMobile ? 420 : 520),
                                      padding: EdgeInsets.all(isMobile ? 8 : 12),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(12),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(0.08),
                                            blurRadius: 8,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                'Bitcoin Balance',
                                                style: (isMobile
                                                        ? theme.textTheme.bodySmall
                                                        : theme.textTheme.bodyMedium)
                                                    ?.copyWith(color: Colors.grey[600]),
                                              ),
                                              TextButton.icon(
                                                onPressed: () => app.refreshOnchainBalance(),
                                                icon: Icon(Icons.refresh,
                                                    size: isMobile ? 12 : 14),
                                                label: const Text('Refresh'),
                                                style: TextButton.styleFrom(
                                                  foregroundColor:
                                                      const Color(0xFFF7931A),
                                                  padding: EdgeInsets.symmetric(
                                                    horizontal: isMobile ? 4 : 6,
                                                    vertical: 2,
                                                  ),
                                                  minimumSize: Size.zero,
                                                  tapTargetSize:
                                                      MaterialTapTargetSize.shrinkWrap,
                                                ),
                                              ),
                                            ],
                                          ),
                                          SizedBox(height: isMobile ? 2 : 4),
                                          Text(
                                            '${app.formatBTC(app.btcBalanceSats)} BTC',
                                            style: (isMobile
                                                    ? theme.textTheme.headlineSmall
                                                    : theme.textTheme.headlineMedium)
                                                ?.copyWith(
                                              fontWeight: FontWeight.bold,
                                              color: const Color(0xFFF7931A),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '₹${(app.btcBalanceSats / 100000000 * app.btcInrRate).toStringAsFixed(2)}',
                                            style: (isMobile
                                                    ? theme.textTheme.titleSmall
                                                    : theme.textTheme.titleMedium)
                                                ?.copyWith(color: Colors.grey[600]),
                                          ),
                                          SizedBox(height: isMobile ? 1 : 2),
                                          Text(
                                            'Rate: ₹${app.btcInrRate} per BTC',
                                            style: theme.textTheme.bodySmall?.copyWith(
                                              color: Colors.grey[500],
                                              fontSize: isMobile ? 9 : 10,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // ------- BODY -------
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(isMobile ? 16 : 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Quick Actions',
                    style: (isMobile
                            ? theme.textTheme.titleMedium
                            : theme.textTheme.titleLarge)
                        ?.copyWith(fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: isMobile ? 12 : 16),

                  // Grid embedded correctly (no extra scroll)
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: isMobile ? 2 : 3,
                    mainAxisSpacing: isMobile ? 12 : 16,
                    crossAxisSpacing: isMobile ? 12 : 16,
                    childAspectRatio: isMobile ? 1.2 : 1.1,
                    children: [
                      _buildActionCard(
                        context,
                        icon: Icons.qr_code_scanner,
                        title: 'Scan & Pay',
                        subtitle: isMobile ? 'QR Code' : 'Scan QR Code',
                        color: const Color(0xFF4CAF50),
                        onTap: () => _navigateToScanAndPay(context),
                        isMobile: isMobile,
                      ),
                      _buildActionCard(
                        context,
                        icon: Icons.account_balance,
                        title: 'Cash Out',
                        subtitle: isMobile ? 'Withdraw' : 'Withdraw Bitcoin',
                        color: const Color(0xFF2196F3),
                        onTap: () => _showCashOutDialog(context, context.read<AppState>()),
                        isMobile: isMobile,
                      ),
                      _buildActionCard(
                        context,
                        icon: Icons.receipt_long,
                        title: 'Transactions',
                        subtitle: isMobile ? 'View all' : 'View all payments',
                        color: const Color(0xFF9C27B0),
                        onTap: () => _navigateToTransactions(context),
                        isMobile: isMobile,
                      ),
                    ],
                  ),

                  SizedBox(height: isMobile ? 24 : 32),

                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Recent Transactions',
                          style: (isMobile
                                  ? theme.textTheme.titleMedium
                                  : theme.textTheme.titleLarge)
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _navigateToTransactions(context),
                        child: Text(
                          'View All',
                          style: TextStyle(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: isMobile ? 12 : 16),
                  TransactionsPreview(isMobile: isMobile),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
    required bool isMobile,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: EdgeInsets.all(isMobile ? 16 : 20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.all(isMobile ? 12 : 16),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: isMobile ? 24 : 32),
              ),
              SizedBox(height: isMobile ? 8 : 12),
              Text(
                title,
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: isMobile ? 14 : 16),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: isMobile ? 2 : 4),
              Text(
                subtitle,
                style: TextStyle(color: Colors.grey[600], fontSize: isMobile ? 10 : 12),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // NAV: open scanner and start pay flow if result returned
  Future<void> _navigateToScanAndPay(BuildContext context) async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => const ScanPage()),
    );
    if (!mounted) return;

    if (result != null) {
      final vpa = (result['vpa'] as String?)?.trim();
      final name = (result['name'] as String?) ?? 'Vendor';
      final presetInt = result['presetAmountINR'] as int? ??
          (result['amount'] != null ? int.tryParse(result['amount'].toString()) : null);
      await _onPayFlow(context, vpa, name, presetInt);
    }
  }

  // CORE pay flow
  Future<void> _onPayFlow(
      BuildContext ctx, String? vpa, String vendorName, int? presetAmount) async {
    final app = Provider.of<AppState>(ctx, listen: false);
    if (vpa == null || vpa.isEmpty) {
      showSnack(ctx, 'Missing vendor VPA');
      return;
    }

    final amountStr =
        await _showTextInput(ctx, 'Enter amount in INR', presetAmount?.toString() ?? '100');
    if (amountStr == null) return;
    final amountINR = int.tryParse(amountStr) ?? 0;
    if (amountINR <= 0) {
      showSnack(ctx, 'Amount must be > 0');
      return;
    }

    // daily limit
    if (!app.checkDailyLimits(amountINR)) {
      await _showAlert(ctx, 'Daily limit exceeded. Max per day ₹${AppState.DAILY_LIMIT_INR}.');
      return;
    }

    // compute commission and sats
    final commissionInr = app.calculateCommissionInr(amountINR);
    final vendorSats = app.satsForInr(amountINR);
    final commissionSats = app.satsForInr(commissionInr);
    final totalSats = vendorSats + commissionSats;

    if (app.btcBalanceSats < totalSats) {
      await _showAlert(ctx, 'Insufficient BTC balance.');
      return;
    }

    final confirmed = await _showConfirmDetailed(ctx, title: 'Confirm Payment', lines: [
      'To: $vendorName ($vpa)',
      'Amount: ₹$amountINR',
      'Rate: ₹${app.btcInrRate} / BTC',
      'Commission: ₹$commissionInr',
      'Total BTC to deduct: ${app.formatBTC(totalSats)} BTC',
    ]);
    if (!confirmed) return;

    // passcode
    final pin = await _showTextInput(ctx, 'Enter 4-digit passcode', '', obscure: true);
    if (pin == null || pin != demoPasscode) {
      _recordCancelledTx(app, amountINR, vendorSats, commissionSats, totalSats, vpa, vendorName);
      showSnack(ctx, 'Invalid passcode — payment cancelled');
      return;
    }

    // Deduct & mark PROCESSING
    app.deductSats(totalSats);
    final pendingTxId = _uuid.v4();
    final pendingTx = Tx(
      id: pendingTxId,
      type: TxType.payVendor,
      inrAmount: amountINR,
      commissionInr: commissionInr,
      btcSats: vendorSats,
      commissionSats: commissionSats,
      totalBtcSats: totalSats,
      vpa: vpa,
      vendorName: vendorName,
      status: 'PROCESSING',
      rateInrPerBtc: app.btcInrRate,
      createdAt: DateTime.now().toIso8601String(),
    );
    app.addTx(pendingTx);

    // Razorpay payout (demo)
    final amountPaise = amountINR * 100;
    Map<String, dynamic>? result;
    try {
      result = await _razorpay.createPayout(
        upiId: vpa,
        amountPaise: amountPaise,
        purpose: 'B.UPI Vendor Payment',
      );
    } catch (e) {
      app.addSats(totalSats);
      _updateTxStatusLocally(app, pendingTxId, 'FAILED', failureReason: e.toString());
      showSnack(ctx, 'Payout creation failed: ${e.toString()} — funds refunded');
      return;
    }

    final payoutId = result?['payoutId'] as String?;
    if (payoutId != null && payoutId.isNotEmpty) {
      _attachStacksRef(app, pendingTxId,
          {'type': 'razorpay_payout', 'payoutId': payoutId, 'referenceId': result?['referenceId'] ?? ''});

      Future.delayed(const Duration(seconds: 3), () async {
        final statusResp = await _razorpay.getPayout(payoutId);
        final status = statusResp != null ? (statusResp['status']?.toString() ?? '') : '';
        if (status.toLowerCase().contains('processed') || status.toLowerCase().contains('completed')) {
          _updateTxStatusLocally(app, pendingTxId, 'COMPLETED', payoutExtra: statusResp);
          showSnack(ctx, 'Payment completed (payout id $payoutId)');
        } else if (status.toLowerCase().contains('failed')) {
          app.addSats(totalSats);
          _updateTxStatusLocally(app, pendingTxId, 'FAILED',
              failureReason: statusResp?['failure_reason']?.toString() ?? 'failed');
          showSnack(ctx, 'Payout failed — funds refunded');
        } else {
          _updateTxStatusLocally(app, pendingTxId, 'UPI_INITIATED', payoutExtra: statusResp);
          showSnack(ctx, 'Payout initiated (payout id $payoutId).');
        }
      });
    } else {
      app.addSats(totalSats);
      _updateTxStatusLocally(app, pendingTxId, 'FAILED', failureReason: 'No payoutId returned');
      showSnack(ctx, 'Payout failed (no id) — funds refunded');
    }
  }

  // helper: record cancelled tx
  void _recordCancelledTx(AppState app, int amountINR, int vendorSats, int commissionSats,
      int totalSats, String vpa, String vendorName) {
    final tx = Tx(
      id: _uuid.v4(),
      type: TxType.payVendor,
      inrAmount: amountINR,
      commissionInr: app.calculateCommissionInr(amountINR),
      btcSats: vendorSats,
      commissionSats: commissionSats,
      totalBtcSats: totalSats,
      vpa: vpa,
      vendorName: vendorName,
      status: 'CANCELLED',
      rateInrPerBtc: app.btcInrRate,
      createdAt: DateTime.now().toIso8601String(),
    );
    app.addTx(tx);
  }

  void _updateTxStatusLocally(AppState app, String txId, String status,
      {String? failureReason, Map? payoutExtra}) {
    final idx = app.transactions.indexWhere((t) => t.id == txId);
    if (idx == -1) return;
    final t = app.transactions[idx];
    final updated = Tx(
      id: t.id,
      type: t.type,
      inrAmount: t.inrAmount,
      commissionInr: t.commissionInr,
      btcSats: t.btcSats,
      commissionSats: t.commissionSats,
      totalBtcSats: t.totalBtcSats,
      vpa: t.vpa,
      vendorName: t.vendorName,
      btcAddress: t.btcAddress,
      status: status,
      rateInrPerBtc: t.rateInrPerBtc,
      createdAt: t.createdAt,
      stacksRef: {...?t.stacksRef, 'payout_extra': payoutExtra, 'failure': failureReason},
    );
    app.transactions[idx] = updated;
    app.save();
    app.notifyListeners();
  }

  void _attachStacksRef(AppState app, String txId, Map data) {
    final idx = app.transactions.indexWhere((t) => t.id == txId);
    if (idx == -1) return;
    final t = app.transactions[idx];
    final updated = Tx(
      id: t.id,
      type: t.type,
      inrAmount: t.inrAmount,
      commissionInr: t.commissionInr,
      btcSats: t.btcSats,
      commissionSats: t.commissionSats,
      totalBtcSats: t.totalBtcSats,
      vpa: t.vpa,
      vendorName: t.vendorName,
      btcAddress: t.btcAddress,
      status: t.status,
      rateInrPerBtc: t.rateInrPerBtc,
      createdAt: t.createdAt,
      stacksRef: {...?t.stacksRef, ...data},
    );
    app.transactions[idx] = updated;
    app.save();
    app.notifyListeners();
  }

  // -------------------------
  // CASH OUT (integrated)
  // -------------------------
  void _showCashOutDialog(BuildContext context, AppState app) {
    final amountController = TextEditingController();
    final addressController = TextEditingController();
    final theme = Theme.of(context);
    final screenSize = MediaQuery.of(context).size;
    final isMobile = screenSize.width < 600;

    final formKey = GlobalKey<FormState>();
    bool isSubmitting = false;
    String? errorText;

    bool _isValidBtcAddr(String a) {
      final s = a.trim();
      final testnet = RegExp(r'^(tb1|bcrt1|[mn2])[a-zA-HJ-NP-Z0-9]{20,}$', caseSensitive: false);
      final mainnet = RegExp(r'^(bc1|[13])[a-zA-HJ-NP-Z0-9]{20,}$', caseSensitive: false);
      return kUseBitcoinTestnet ? testnet.hasMatch(s) : mainnet.hasMatch(s);
    }

    Future<Map<String, dynamic>> _postCashout({
      required String btcAddress,
      required int amountSats,
    }) async {
      final uri = Uri.parse('$kHelperBaseUrl/cashout');
      final resp = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'amountSats': amountSats,
          'btcAddress': btcAddress,
        }),
      );
      final body = jsonDecode(resp.body.isNotEmpty ? resp.body : '{}');
      if (resp.statusCode >= 200 && resp.statusCode < 300 && (body['ok'] == true)) {
        return body as Map<String, dynamic>;
      }
      throw body['details'] ?? body['error'] ?? 'Cash-out failed';
    }

    showDialog(
      context: context,
      barrierDismissible: !isSubmitting,
      builder: (context) {
        return StatefulBuilder(
          builder: (ctx, setState) => AlertDialog(
            title: Row(
              children: [
                Icon(Icons.account_balance, color: theme.colorScheme.primary),
                SizedBox(width: isMobile ? 8 : 12),
                Text(isMobile ? 'Cash Out' : 'Cash Out Bitcoin'),
              ],
            ),
            content: SingleChildScrollView(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Withdraw Bitcoin to your wallet:',
                          style: theme.textTheme.bodyMedium),
                      SizedBox(height: isMobile ? 12 : 16),
                      TextFormField(
                        controller: amountController,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: false),
                        decoration: InputDecoration(
                          labelText: 'Amount (sats)',
                          hintText: '100000',
                          prefixIcon: const Icon(Icons.attach_money),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        validator: (v) {
                          final n = int.tryParse(v?.trim() ?? '');
                          if (n == null || n <= 0) return 'Enter sats > 0';
                          if (n > app.btcBalanceSats) return 'Insufficient balance';
                          return null;
                        },
                      ),
                      SizedBox(height: isMobile ? 12 : 16),
                      TextFormField(
                        controller: addressController,
                        decoration: InputDecoration(
                          labelText: 'Bitcoin Address',
                          hintText: kUseBitcoinTestnet ? 'tb1q...' : 'bc1q...',
                          prefixIcon: const Icon(Icons.account_balance_wallet),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty || !_isValidBtcAddr(v))
                                ? 'Enter a valid Bitcoin address'
                                : null,
                      ),
                      if (errorText != null) ...[
                        const SizedBox(height: 12),
                        Text(errorText!, style: const TextStyle(color: Colors.red)),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        'Available: ${app.formatBTC(app.btcBalanceSats)} BTC',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: isSubmitting
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setState(() {
                          isSubmitting = true;
                          errorText = null;
                        });

                        final amount = int.parse(amountController.text.trim());
                        final address = addressController.text.trim();

                        // Create pending tx & optimistic deduct (like pay flow)
                        final pendingId = _uuid.v4();
                        final tx = Tx(
                          id: pendingId,
                          type: TxType.cashOut,
                          inrAmount: 0,
                          commissionInr: 0,
                          btcSats: amount,
                          commissionSats: 0,
                          totalBtcSats: amount,
                          btcAddress: address,
                          status: 'PROCESSING',
                          rateInrPerBtc: app.btcInrRate,
                          createdAt: DateTime.now().toIso8601String(),
                        );
                        app.deductSats(amount);
                        app.addTx(tx);

                        try {
                          final result = await _postCashout(
                            btcAddress: address,
                            amountSats: amount,
                          );

                          // Attach refs & mark complete
                          _attachStacksRef(app, pendingId, {
                            'type': 'cashout',
                            'stacksTxId': result['stacksTxId'],
                            'btcTxId': result['btcTxId'],
                          });
                          _updateTxStatusLocally(app, pendingId, 'COMPLETED');

                          if (context.mounted) {
                            Navigator.of(context).pop();
                            _showCashoutResult(context, result);
                          }
                        } catch (e) {
                          // Refund on failure
                          app.addSats(amount);
                          _updateTxStatusLocally(app, pendingId, 'FAILED',
                              failureReason: e.toString());
                          setState(() => errorText = e.toString());
                        } finally {
                          if (context.mounted) {
                            setState(() => isSubmitting = false);
                          }
                        }
                      },
                child: isSubmitting
                    ? const SizedBox(
                        width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Withdraw'),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showCashoutResult(BuildContext context, Map<String, dynamic> res) {
    final stacksTxId = res['stacksTxId'] as String?;
    final btcTxId = res['btcTxId'] as String?;
    final feeSats = res['feeSats'];
    final changeSats = res['changeSats'];

    final stacksExplorer = stacksTxId != null
        ? 'https://explorer.stacks.co/txid/$stacksTxId?chain=testnet'
        : null;
    final btcExplorer = btcTxId != null
        ? (kUseBitcoinTestnet
            ? 'https://mempool.space/testnet/tx/$btcTxId'
            : 'https://mempool.space/tx/$btcTxId')
        : null;

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Cash-out submitted',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            if (stacksTxId != null) SelectableText('Stacks tx: $stacksTxId'),
            if (btcTxId != null) SelectableText('Bitcoin tx: $btcTxId'),
            const SizedBox(height: 8),
            if (feeSats != null) Text('Network fee (sats): $feeSats'),
            if (changeSats != null) Text('Change (sats): $changeSats'),
            const SizedBox(height: 12),
            Row(
              children: [
                if (stacksExplorer != null)
                  TextButton(
                    onPressed: () => _toastUrl(context, stacksExplorer),
                    child: const Text('View Stacks'),
                  ),
                if (btcExplorer != null)
                  TextButton(
                    onPressed: () => _toastUrl(context, btcExplorer),
                    child: const Text('View Bitcoin'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // small UI helpers (dialogs) used by pay flow
  Future<String?> _showTextInput(BuildContext ctx, String title, String placeholder,
      {bool obscure = false}) {
    final controller = TextEditingController(text: placeholder);
    final theme = Theme.of(ctx);

    return showDialog<String>(
      context: ctx,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                obscure ? Icons.lock : Icons.edit,
                color: theme.colorScheme.primary,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(title)),
          ],
        ),
        content: SingleChildScrollView(
          child: TextField(
            controller: controller,
            obscureText: obscure,
            keyboardType: TextInputType.text,
            autofocus: true,
            decoration: InputDecoration(
              hintText: placeholder,
              prefixIcon: obscure ? const Icon(Icons.lock) : const Icon(Icons.edit),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              filled: true,
              fillColor: Colors.grey[50],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<bool> _showConfirmDetailed(BuildContext ctx,
      {required String title, required List<String> lines}) {
    final theme = Theme.of(ctx);

    return showDialog<bool>(
      context: ctx,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.info_outline, color: theme.colorScheme.primary, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(title)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: lines
                .map(
                  (line) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(top: 6, right: 8),
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        Expanded(child: Text(line)),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    ).then((v) => v ?? false);
  }

  Future<void> _showAlert(BuildContext ctx, String message) {
    final theme = Theme.of(ctx);

    return showDialog<void>(
      context: ctx,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.colorScheme.error.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.warning, color: theme.colorScheme.error, size: 20),
            ),
            const SizedBox(width: 12),
            const Text('Alert'),
          ],
        ),
        content: SingleChildScrollView(child: Text(message)),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void showSnack(BuildContext ctx, String msg) {
    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _navigateToTransactions(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(builder: (context) => const TransactionsPage()));
  }

  void _toastUrl(BuildContext context, String url) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Open: $url')));
  }
}

// TransactionsPreview and TransactionsPage (unchanged except minor safety for sizes)
class TransactionsPreview extends StatelessWidget {
  final bool isMobile;

  const TransactionsPreview({super.key, this.isMobile = false});

  @override
  Widget build(BuildContext context) {
    final app = Provider.of<AppState>(context);
    final txs = app.transactions.take(isMobile ? 2 : 3).toList();
    final theme = Theme.of(context);

    if (txs.isEmpty) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(isMobile ? 24 : 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.receipt_long, size: isMobile ? 48 : 64, color: Colors.grey[400]),
            SizedBox(height: isMobile ? 12 : 16),
            Text(
              'No transactions yet',
              style: (isMobile ? theme.textTheme.titleSmall : theme.textTheme.titleMedium)
                  ?.copyWith(color: Colors.grey[600]),
            ),
            SizedBox(height: isMobile ? 4 : 8),
            Text(
              isMobile ? 'Recent payments will appear here' : 'Your recent payments will appear here',
              textAlign: TextAlign.center,
              style: (isMobile ? theme.textTheme.bodySmall : theme.textTheme.bodyMedium)
                  ?.copyWith(color: Colors.grey[500]),
            ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: txs.map((tx) => _buildTransactionCard(tx, theme, isMobile)).toList(),
    );
  }

  Widget _buildTransactionCard(Tx tx, ThemeData theme, bool isMobile) {
    return Card(
      margin: EdgeInsets.only(bottom: isMobile ? 8 : 12),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 12 : 16),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(isMobile ? 8 : 12),
              decoration: BoxDecoration(
                color: _getTransactionColor(tx.type).withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                _getTransactionIcon(tx.type),
                color: _getTransactionColor(tx.type),
                size: isMobile ? 20 : 24,
              ),
            ),
            SizedBox(width: isMobile ? 12 : 16),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _getTransactionTitle(tx),
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: isMobile ? 14 : 16),
                  ),
                  SizedBox(height: isMobile ? 2 : 4),
                  Text(
                    _formatTransactionTime(tx.createdAt),
                    style: TextStyle(color: Colors.grey[600], fontSize: isMobile ? 10 : 12),
                  ),
                ],
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${(tx.totalBtcSats / AppState.SATS_PER_BTC).toStringAsFixed(8)} BTC',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: _getTransactionColor(tx.type),
                    fontSize: isMobile ? 12 : 14,
                  ),
                ),
                SizedBox(height: isMobile ? 2 : 4),
                Text(
                  tx.status,
                  style: TextStyle(color: Colors.grey[500], fontSize: isMobile ? 9 : 10),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _getTransactionColor(TxType type) {
    switch (type) {
      case TxType.payVendor:
        return const Color(0xFF4CAF50);
      case TxType.cashOut:
        return const Color(0xFF2196F3);
    }
  }

  IconData _getTransactionIcon(TxType type) {
    switch (type) {
      case TxType.payVendor:
        return Icons.payment;
      case TxType.cashOut:
        return Icons.account_balance;
    }
  }

  String _getTransactionTitle(Tx tx) {
    switch (tx.type) {
      case TxType.payVendor:
        return tx.vendorName ?? 'Payment';
      case TxType.cashOut:
        return 'Cash Out';
    }
  }

  String _formatTransactionTime(String createdAt) {
    try {
      final date = DateTime.parse(createdAt);
      final now = DateTime.now();
      final difference = now.difference(date);
      if (difference.inDays > 0) return '${difference.inDays}d ago';
      if (difference.inHours > 0) return '${difference.inHours}h ago';
      if (difference.inMinutes > 0) return '${difference.inMinutes}m ago';
      return 'Just now';
    } catch (_) {
      return 'Unknown';
    }
  }
}

class TransactionsPage extends StatelessWidget {
  const TransactionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Transactions'),
        backgroundColor: const Color(0xFFF7931A),
        foregroundColor: Colors.white,
      ),
      body: Consumer<AppState>(
        builder: (context, app, child) {
          if (app.transactions.isEmpty) {
            return const Center(child: Text('No transactions yet'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: app.transactions.length,
            itemBuilder: (context, index) {
              final tx = app.transactions[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: Icon(
                    tx.type == TxType.payVendor ? Icons.payment : Icons.account_balance,
                    color: tx.type == TxType.payVendor
                        ? const Color(0xFF4CAF50)
                        : const Color(0xFF2196F3),
                  ),
                  title: Text(tx.type == TxType.payVendor ? (tx.vendorName ?? 'Payment') : 'Cash Out'),
                  subtitle: Text(
                    '${(tx.totalBtcSats / AppState.SATS_PER_BTC).toStringAsFixed(8)} BTC • ${tx.status}',
                  ),
                  trailing: Text(
                    DateTime.parse(tx.createdAt).toString().split(' ')[0],
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
