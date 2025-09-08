// lib/pages/scan_page.dart
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  final MobileScannerController cameraController = MobileScannerController();
  final TextEditingController _upiController = TextEditingController();
  bool _isFlashOn = false;
  bool _isCameraFrontFacing = false;
  bool _showManualInput = false;
  bool _processingScan = false;

  @override
  void dispose() {
    try {
      cameraController.dispose();
    } catch (_) {}
    _upiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenSize = MediaQuery.of(context).size;
    final isMobile = screenSize.width < 600;

    return Scaffold(
      backgroundColor: theme.colorScheme.background,
      appBar: AppBar(
        title: Text(isMobile ? 'Scan QR' : 'Scan UPI QR Code'),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(_isFlashOn ? Icons.flash_on : Icons.flash_off),
            onPressed: () {
              setState(() {
                _isFlashOn = !_isFlashOn;
              });
              try {
                cameraController.toggleTorch();
              } catch (_) {}
            },
            tooltip: _isFlashOn ? 'Turn off flash' : 'Turn on flash',
          ),
          IconButton(
            icon: Icon(_isCameraFrontFacing ? Icons.camera_front : Icons.camera_rear),
            onPressed: () {
              setState(() {
                _isCameraFrontFacing = !_isCameraFrontFacing;
              });
              try {
                cameraController.switchCamera();
              } catch (_) {}
            },
            tooltip: _isCameraFrontFacing ? 'Switch to back camera' : 'Switch to front camera',
          ),
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () {
              _stopCameraSafely().whenComplete(() {
                if (mounted) Navigator.of(context).pop(null);
              });
            },
            tooltip: 'Cancel',
          ),
        ],
      ),
      body: Column(
        children: [
          if (!_showManualInput) _buildScannerWidget(isMobile),
          if (_showManualInput) _buildManualInputWidget(isMobile),
          _buildToggleButton(isMobile),
        ],
      ),
    );
  }

  Widget _buildScannerWidget(bool isMobile) {
    final theme = Theme.of(context);

    return Expanded(
      child: Stack(
        children: [
          MobileScanner(
            controller: cameraController,
            onDetect: (capture) {
              if (_processingScan) return;
              final List<Barcode> barcodes = capture.barcodes;
              for (final barcode in barcodes) {
                final rv = barcode.rawValue;
                final rb = barcode.rawBytes;
                if (rv != null || (rb != null && rb.isNotEmpty)) {
                  _processingScan = true; // mark processing
                  _handleScannedValue(rv ?? String.fromCharCodes(rb!), rawBytes: rb);
                  break;
                }
              }
            },
          ),
          CustomPaint(
            painter: ScannerOverlay(isMobile: isMobile),
            child: Container(),
          ),
          Positioned(
            top: isMobile ? 16 : 20,
            left: isMobile ? 16 : 20,
            right: isMobile ? 16 : 20,
            child: Container(
              padding: EdgeInsets.all(isMobile ? 12 : 16),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.6),
                borderRadius: BorderRadius.circular(isMobile ? 8 : 12),
              ),
              child: Text(
                isMobile ? 'Position QR code in frame' : 'Position the QR code within the frame',
                style: (isMobile ? Theme.of(context).textTheme.bodySmall : Theme.of(context).textTheme.bodyMedium)?.copyWith(
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildManualInputWidget(bool isMobile) {
    final theme = Theme.of(context);

    return Expanded(
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 16.0 : 24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: EdgeInsets.all(isMobile ? 16 : 20),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(isMobile ? 40 : 50),
              ),
              child: Icon(
                Icons.keyboard,
                size: isMobile ? 36 : 48,
                color: theme.colorScheme.primary,
              ),
            ),
            SizedBox(height: isMobile ? 16 : 24),
            Text(
              isMobile ? 'Enter UPI' : 'Enter UPI Details',
              style: (isMobile ? theme.textTheme.titleLarge : theme.textTheme.headlineSmall)?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: isMobile ? 4 : 8),
            Text(
              isMobile ? 'Enter UPI ID manually' : 'Enter UPI ID or payment link manually',
              style: (isMobile ? theme.textTheme.bodySmall : theme.textTheme.bodyMedium)?.copyWith(
                color: Colors.grey[600],
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: isMobile ? 20 : 32),
            TextField(
              controller: _upiController,
              decoration: InputDecoration(
                labelText: isMobile ? 'UPI ID' : 'UPI ID or Payment Link',
                hintText: isMobile ? 'username@upi' : 'e.g., username@upi or upi://pay?pa=...',
                prefixIcon: const Icon(Icons.payment),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(isMobile ? 8 : 12),
                ),
                filled: true,
                fillColor: Colors.grey[50],
              ),
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.done,
              onSubmitted: (value) {
                if (value.isNotEmpty) {
                  _handleScannedValue(value);
                }
              },
            ),
            SizedBox(height: isMobile ? 16 : 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  if (_upiController.text.isNotEmpty) {
                    _handleScannedValue(_upiController.text);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Please enter a UPI ID or payment link')),
                    );
                  }
                },
                icon: const Icon(Icons.check),
                label: Text(isMobile ? 'Process' : 'Process UPI'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToggleButton(bool isMobile) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 12.0 : 16.0),
      child: OutlinedButton.icon(
        onPressed: () {
          setState(() {
            _showManualInput = !_showManualInput;
          });
        },
        icon: Icon(_showManualInput ? Icons.qr_code_scanner : Icons.keyboard),
        label: Text(_showManualInput ? (isMobile ? 'Scan QR' : 'Scan QR Code') : (isMobile ? 'Enter' : 'Enter Manually')),
      ),
    );
  }

  Future<void> _stopCameraSafely() async {
    try {
      await cameraController.stop();
    } catch (_) {
      try {
        cameraController.dispose();
      } catch (_) {}
    }
  }

  // ======================
  // Robust parsing logic
  // ======================
  Future<void> _handleScannedValue(String value, {Uint8List? rawBytes}) async {
    // guard double-firing
    if (_processingScan == true && mounted) {
      // already processing — allow only one
    }
    _processingScan = true;

    String raw = (value ?? '').trim();

    try {
      // 1) If it's a full UPI uri e.g. upi://pay?pa=... -> parse
      if (_containsUpiUri(raw)) {
        final parsed = _parseUpiUriString(raw);
        if (parsed != null && parsed['vpa'] != null) {
          await _stopCameraSafely();
          if (mounted) Navigator.of(context).pop(parsed);
          return;
        }
      }

      // 2) Percent-decode (some providers percent-encode the payload)
      try {
        final decoded = Uri.decodeFull(raw);
        if (decoded != raw) {
          raw = decoded;
          if (_containsUpiUri(raw)) {
            final parsed = _parseUpiUriString(raw);
            if (parsed != null && parsed['vpa'] != null) {
              await _stopCameraSafely();
              if (mounted) Navigator.of(context).pop(parsed);
              return;
            }
          }
        }
      } catch (_) {}

      // 3) Try quick regex VPA search (strict)
      final vpaCandidate = _findVpaInString(raw);
      if (vpaCandidate != null) {
        final out = {'vpa': vpaCandidate, 'name': 'Vendor', 'presetAmountINR': null};
        await _stopCameraSafely();
        if (mounted) Navigator.of(context).pop(out);
        return;
      }

      // 4) Try decoding raw bytes to text and search
      if (rawBytes != null && rawBytes.isNotEmpty) {
        try {
          final asLatin1 = String.fromCharCodes(rawBytes);
          final m = _findVpaInString(asLatin1);
          if (m != null) {
            final out = {'vpa': m, 'name': 'Vendor', 'presetAmountINR': null};
            await _stopCameraSafely();
            if (mounted) Navigator.of(context).pop(out);
            return;
          }
          if (_containsUpiUri(asLatin1)) {
            final parsed = _parseUpiUriString(asLatin1);
            if (parsed != null && parsed['vpa'] != null) {
              await _stopCameraSafely();
              if (mounted) Navigator.of(context).pop(parsed);
              return;
            }
          }
        } catch (_) {}
      }

      // 5) If looks like hex (BharatQR / EMV QR), try hex -> bytes -> text and also do simple EMV TLV parsing.
      final hexCandidate = raw.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '');
      if (hexCandidate.length >= 40 && hexCandidate.length % 2 == 0) {
        try {
          final bytes = _hexToBytes(hexCandidate);
          final text = String.fromCharCodes(bytes);
          // try text for upi uri or vpa
          if (_containsUpiUri(text)) {
            final parsed = _parseUpiUriString(text);
            if (parsed != null && parsed['vpa'] != null) {
              await _stopCameraSafely();
              if (mounted) Navigator.of(context).pop(parsed);
              return;
            }
          }
          final vpaFromHex = _findVpaInString(text);
          if (vpaFromHex != null) {
            final out = {'vpa': vpaFromHex, 'name': 'Vendor', 'presetAmountINR': null};
            await _stopCameraSafely();
            if (mounted) Navigator.of(context).pop(out);
            return;
          }

          // Try very lightweight EMV TLV extraction (pull out readable sub-values)
          final emvText = _tryEmvToText(bytes);
          if (emvText != null) {
            if (_containsUpiUri(emvText)) {
              final parsed = _parseUpiUriString(emvText);
              if (parsed != null && parsed['vpa'] != null) {
                await _stopCameraSafely();
                if (mounted) Navigator.of(context).pop(parsed);
                return;
              }
            }
            final v = _findVpaInString(emvText, permissive: true);
            if (v != null) {
              final out = {'vpa': v, 'name': 'Vendor', 'presetAmountINR': null};
              await _stopCameraSafely();
              if (mounted) Navigator.of(context).pop(out);
              return;
            }
          }
        } catch (_) {}
      }

      // 6) Last resort: permissive VPA search in raw
      final perm = _findVpaInString(raw, permissive: true);
      if (perm != null) {
        final out = {'vpa': perm, 'name': 'Vendor', 'presetAmountINR': null};
        await _stopCameraSafely();
        if (mounted) Navigator.of(context).pop(out);
        return;
      }

      // Nothing matched — let user know and keep scanning (or allow manual)
      _processingScan = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not parse VPA. Raw len=${raw.length}. Please try again or enter manually.')),
        );
      }
    } catch (e) {
      _processingScan = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Scan parse error: ${e.toString()}')));
      }
    }
  }

  bool _containsUpiUri(String s) {
    return s.toLowerCase().contains('upi://') || s.toLowerCase().contains('upi%3a%2f%2f') || s.toLowerCase().contains('upi%3A%2F%2F');
  }

  Map<String, dynamic>? _parseUpiUriString(String uriStr) {
    try {
      // Some EMV payloads embed the pay uri directly; ensure we extract the substring starting at upi://
      final lower = uriStr.toLowerCase();
      if (lower.contains('upi://')) {
        final start = lower.indexOf('upi://');
        uriStr = uriStr.substring(start);
      } else {
        // keep original
      }

      final uri = Uri.parse(uriStr);
      String? pa = uri.queryParameters['pa'] ?? uri.queryParameters['pa:'] ?? uri.queryParameters['vpa'];
      String? pn = uri.queryParameters['pn'] ?? uri.queryParameters['pn:'] ?? uri.queryParameters['name'];
      final amtRaw = uri.queryParameters['am'] ?? uri.queryParameters['amount'];
      int? preset;
      if (amtRaw != null) {
        final parsed = double.tryParse(amtRaw.replaceAll(',', ''));
        if (parsed != null) preset = parsed.round();
      }
      if (pa != null && pa.isNotEmpty) {
        return {
          'vpa': pa,
          'name': pn ?? 'Vendor',
          'amount': preset != null ? preset.toString() : null,
          'presetAmountINR': preset
        };
      }
    } catch (_) {}
    return null;
  }

  String? _findVpaInString(String s, {bool permissive = false}) {
    // strict VPA regex: alnum._- {2,}@ domain-like
    final strict = RegExp(r'([a-zA-Z0-9._\-\+]{2,}@[a-zA-Z0-9.\-]{2,})');
    final permissiveRegex = RegExp(r'([^\s]{2,}@[^@\s]{2,})'); // looser
    final m = strict.firstMatch(s);
    if (m != null) return m.group(1);
    if (permissive) {
      final m2 = permissiveRegex.firstMatch(s);
      if (m2 != null) return m2.group(1);
    }
    return null;
  }

  // try convert hex bytes to readable text by interpreting TLV-ish structures
  String? _tryEmvToText(Uint8List bytes) {
    try {
      // Attempt to extract ASCII substrings longer than 4 chars
      final text = String.fromCharCodes(bytes);
      final candidates = <String>[];
      final reg = RegExp(r'[ -~]{4,}'); // printable ascii runs
      for (final m in reg.allMatches(text)) {
        final sub = m.group(0);
        if (sub != null && sub.length >= 4) candidates.add(sub);
      }
      if (candidates.isNotEmpty) return candidates.join(' ');
    } catch (_) {}
    return null;
  }

  Uint8List _hexToBytes(String hex) {
    final len = hex.length;
    final result = Uint8List(len ~/ 2);
    for (var i = 0; i < len; i += 2) {
      final byte = int.parse(hex.substring(i, i + 2), radix: 16);
      result[i ~/ 2] = byte;
    }
    return result;
  }
}

class ScannerOverlay extends CustomPainter {
  final bool isMobile;

  ScannerOverlay({this.isMobile = false});

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final centerX = width / 2;
    final centerY = height / 2;
    final scanAreaSize = isMobile ? 220.0 : 300.0;

    final backgroundPaint = Paint()..color = Colors.black.withOpacity(0.5);
    canvas.drawRect(Rect.fromLTWH(0, 0, width, height), backgroundPaint);

    final clearPaint = Paint()..blendMode = BlendMode.clear;
    canvas.drawRect(Rect.fromCenter(center: Offset(centerX, centerY), width: scanAreaSize, height: scanAreaSize), clearPaint);

    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;

    final scanRect = Rect.fromCenter(center: Offset(centerX, centerY), width: scanAreaSize, height: scanAreaSize);
    canvas.drawRRect(RRect.fromRectAndRadius(scanRect, const Radius.circular(18)), borderPaint);

    final cornerPaint = Paint()
      ..color = const Color(0xFFF7931A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = isMobile ? 4.0 : 6.0
      ..strokeCap = StrokeCap.round;

    final cornerLength = isMobile ? 22.0 : 30.0;
    final cornerOffset = scanAreaSize / 2;
    final cornerOffsetFromEdge = isMobile ? 8.0 : 10.0;

    // draw 4 corners
    // top-left
    canvas.drawLine(
      Offset(centerX - cornerOffset + cornerOffsetFromEdge, centerY - cornerOffset + cornerOffsetFromEdge),
      Offset(centerX - cornerOffset + cornerLength, centerY - cornerOffset + cornerOffsetFromEdge),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(centerX - cornerOffset + cornerOffsetFromEdge, centerY - cornerOffset + cornerOffsetFromEdge),
      Offset(centerX - cornerOffset + cornerOffsetFromEdge, centerY - cornerOffset + cornerLength),
      cornerPaint,
    );

    // top-right
    canvas.drawLine(
      Offset(centerX + cornerOffset - cornerOffsetFromEdge, centerY - cornerOffset + cornerOffsetFromEdge),
      Offset(centerX + cornerOffset - cornerLength, centerY - cornerOffset + cornerOffsetFromEdge),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(centerX + cornerOffset - cornerOffsetFromEdge, centerY - cornerOffset + cornerOffsetFromEdge),
      Offset(centerX + cornerOffset - cornerOffsetFromEdge, centerY - cornerOffset + cornerLength),
      cornerPaint,
    );

    // bottom-left
    canvas.drawLine(
      Offset(centerX - cornerOffset + cornerOffsetFromEdge, centerY + cornerOffset - cornerOffsetFromEdge),
      Offset(centerX - cornerOffset + cornerLength, centerY + cornerOffset - cornerOffsetFromEdge),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(centerX - cornerOffset + cornerOffsetFromEdge, centerY + cornerOffset - cornerOffsetFromEdge),
      Offset(centerX - cornerOffset + cornerOffsetFromEdge, centerY + cornerOffset - cornerLength),
      cornerPaint,
    );

    // bottom-right
    canvas.drawLine(
      Offset(centerX + cornerOffset - cornerOffsetFromEdge, centerY + cornerOffset - cornerOffsetFromEdge),
      Offset(centerX + cornerOffset - cornerLength, centerY + cornerOffset - cornerOffsetFromEdge),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(centerX + cornerOffset - cornerOffsetFromEdge, centerY + cornerOffset - cornerOffsetFromEdge),
      Offset(centerX + cornerOffset - cornerOffsetFromEdge, centerY + cornerOffset - cornerLength),
      cornerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
