// lib/models.dart

enum TxType { payVendor, cashOut }

class Tx {
  final String id;
  final TxType type;
  final int inrAmount; // integer INR (not paise)
  final int commissionInr;
  final int btcSats;
  final int commissionSats;
  final int totalBtcSats;
  final String? vpa;
  final String? vendorName;
  final String? btcAddress;
  final String status;
  final int rateInrPerBtc;
  final String createdAt;

  /// free-form structured metadata from external systems (e.g. payoutId, txid)
  final Map<String, dynamic>? stacksRef;

  Tx({
    required this.id,
    required this.type,
    required this.inrAmount,
    required this.commissionInr,
    required this.btcSats,
    required this.commissionSats,
    required this.totalBtcSats,
    this.vpa,
    this.vendorName,
    this.btcAddress,
    required this.status,
    required this.rateInrPerBtc,
    required this.createdAt,
    this.stacksRef,
  });

  factory Tx.fromJson(Map<String, dynamic> j) {
    return Tx(
      id: j['id'] as String,
      type: (j['type'] as String?) == 'cashOut' ? TxType.cashOut : TxType.payVendor,
      inrAmount: (j['inrAmount'] is int) ? j['inrAmount'] as int : int.tryParse('${j['inrAmount']}') ?? 0,
      commissionInr: (j['commissionInr'] is int) ? j['commissionInr'] as int : int.tryParse('${j['commissionInr']}') ?? 0,
      btcSats: (j['btcSats'] is int) ? j['btcSats'] as int : int.tryParse('${j['btcSats']}') ?? 0,
      commissionSats: (j['commissionSats'] is int) ? j['commissionSats'] as int : int.tryParse('${j['commissionSats']}') ?? 0,
      totalBtcSats: (j['totalBtcSats'] is int) ? j['totalBtcSats'] as int : int.tryParse('${j['totalBtcSats']}') ?? 0,
      vpa: j['vpa'] as String?,
      vendorName: j['vendorName'] as String?,
      btcAddress: j['btcAddress'] as String?,
      status: j['status'] as String? ?? 'UNKNOWN',
      rateInrPerBtc: (j['rateInrPerBtc'] is int) ? j['rateInrPerBtc'] as int : int.tryParse('${j['rateInrPerBtc']}') ?? 0,
      createdAt: j['createdAt'] as String? ?? DateTime.now().toIso8601String(),
      stacksRef: j['stacksRef'] != null
          ? Map<String, dynamic>.from(j['stacksRef'] as Map)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type == TxType.cashOut ? 'cashOut' : 'payVendor',
      'inrAmount': inrAmount,
      'commissionInr': commissionInr,
      'btcSats': btcSats,
      'commissionSats': commissionSats,
      'totalBtcSats': totalBtcSats,
      'vpa': vpa,
      'vendorName': vendorName,
      'btcAddress': btcAddress,
      'status': status,
      'rateInrPerBtc': rateInrPerBtc,
      'createdAt': createdAt,
      'stacksRef': stacksRef,
    };
  }
}
