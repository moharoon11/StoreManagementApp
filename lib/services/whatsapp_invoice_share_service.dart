import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:printing/printing.dart';
import 'package:whatsapp_share_plus/whatsapp_share_plus.dart';

class WhatsAppInvoiceShareService {
  static Future<void> share({
    required Uint8List bytes,
    required String filename,
    required String invoiceNumber,
    required String customerPhone,
    required String total,
  }) async {
    var phone = customerPhone.replaceAll(RegExp(r'\D'), '');
    if (phone.length == 10) phone = '91$phone';
    if (phone.length == 11 && phone.startsWith('0')) {
      phone = '91${phone.substring(1)}';
    }
    if (phone.startsWith('00')) phone = phone.substring(2);
    if (phone.length < 7 || phone.length > 15) {
      throw Exception('A valid customer phone number is required.');
    }
    final message = 'Invoice #$invoiceNumber - Total: $total';
    if (defaultTargetPlatform == TargetPlatform.android) {
      await WhatsAppShare.share(
        phone: phone,
        text: message,
        files: [ShareFile.fromBytes(bytes, name: filename)],
      );
    } else {
      await Printing.sharePdf(
        bytes: bytes,
        filename: filename,
        subject: 'Invoice $invoiceNumber',
        body: message,
      );
    }
  }
}
