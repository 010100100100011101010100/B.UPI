import 'package:url_launcher/url_launcher.dart';

enum UpiStatus { success, fail, unknown }

class UpiService {
  Future<UpiStatus> openUpiIntent({
    required String vpa,
    required String name,
    required int amountInr,
    required String note,
  }) async {
    final uri = Uri.parse(
      'upi://pay?pa=${Uri.encodeComponent(vpa)}&pn=${Uri.encodeComponent(name)}&am=${Uri.encodeComponent(amountInr.toString())}&tn=${Uri.encodeComponent(note)}&cu=INR',
    );

    final can = await canLaunchUrl(uri);
    if (!can) return UpiStatus.fail;

    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    return ok ? UpiStatus.unknown : UpiStatus.fail;
  }
}
