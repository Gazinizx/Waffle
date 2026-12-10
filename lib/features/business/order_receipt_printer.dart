import 'dart:convert';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/backend.dart';

abstract final class OrderReceiptPrinter {
  static Future<void> printOrder({
    required Map<String, dynamic> order,
    required String businessName,
  }) async {
    final status = order['status']?.toString() ?? '';
    final isDelivery = order['fulfillment_type'] == 'delivery';
    final token = order['delivery_location_token']?.toString();
    final canOpenLocation = isDelivery &&
        status != 'completed' &&
        status != 'cancelled' &&
        status != 'rejected' &&
        token != null &&
        token.isNotEmpty;
    final locationUrl = canOpenLocation
        ? '${Backend.projectUrl}/functions/v1/order-location?token=$token'
        : null;
    final items = (order['order_items'] as List? ?? const [])
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
    final document = pw.Document();

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.fromLTRB(18, 20, 18, 20),
        theme: pw.ThemeData.withFont(
          base: pw.Font.helvetica(),
          bold: pw.Font.helveticaBold(),
        ),
        build: (context) => [
          pw.Center(
            child: pw.Text(
              _printable(businessName),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 5),
          pw.Center(child: pw.Text('SIPARIS FISI', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold))),
          pw.Divider(),
          _line('Siparis No', '#${order['order_number'] ?? '-'}'),
          _line('Tarih', _date(order['created_at'])),
          _line('Musteri', _printable(order['customer_name_snapshot']?.toString() ?? '-')),
          _line('Telefon', order['customer_phone_snapshot']?.toString() ?? '-'),
          _line('Teslimat', isDelivery ? 'Paket servis' : 'Gel-al'),
          _line('Odeme', _paymentLabel(order['payment_method']?.toString())),
          pw.Divider(),
          pw.Text('URUNLER', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 7),
          ...items.map((item) {
            final quantity = item['quantity'] ?? 1;
            final name = _printable(item['product_name_snapshot']?.toString() ?? 'Urun');
            final total = (item['line_total'] as num?)?.toDouble() ??
                ((item['unit_price_snapshot'] as num?)?.toDouble() ?? 0) *
                    ((quantity as num).toDouble());
            final options = _options(item);
            return pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Expanded(child: pw.Text('$quantity x $name', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold))),
                      pw.Text('${total.toStringAsFixed(2)} TL', style: const pw.TextStyle(fontSize: 9)),
                    ],
                  ),
                  if (options.isNotEmpty)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(left: 10, top: 3),
                      child: pw.Text(_printable(options.join(', ')), style: const pw.TextStyle(fontSize: 8)),
                    ),
                ],
              ),
            );
          }),
          pw.Divider(),
          _line('Ara toplam', '${_money(order['subtotal'])} TL'),
          _line('Teslimat', '${_money(order['delivery_fee'])} TL'),
          _line('Indirim', '-${_money(order['coupon_discount'])} TL'),
          pw.SizedBox(height: 4),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(vertical: 7),
            decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(width: 1.2), bottom: pw.BorderSide(width: 1.2))),
            child: _line('TOPLAM', '${_money(order['total'])} TL', bold: true),
          ),
          if (isDelivery) ...[
            pw.SizedBox(height: 9),
            pw.Text('TESLIMAT ADRESI', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 3),
            pw.Text(
              status == 'completed'
                  ? 'Teslimat tamamlandi.'
                  : _printable(order['delivery_address_snapshot']?.toString() ?? 'Adres bilgisi yok'),
              style: const pw.TextStyle(fontSize: 8, lineSpacing: 2),
            ),
          ],
          if ((order['customer_note']?.toString().trim().isNotEmpty ?? false)) ...[
            pw.SizedBox(height: 8),
            pw.Text('Musteri notu: ${_printable(order['customer_note'].toString())}', style: const pw.TextStyle(fontSize: 8)),
          ],
          pw.SizedBox(height: 12),
          if (locationUrl != null) ...[
            pw.Center(
              child: pw.BarcodeWidget(
                barcode: pw.Barcode.qrCode(),
                data: locationUrl,
                width: 112,
                height: 112,
                drawText: false,
              ),
            ),
            pw.SizedBox(height: 5),
            pw.Center(child: pw.Text('Adres konumu icin okutun', style: const pw.TextStyle(fontSize: 8))),
            pw.Center(child: pw.Text('Teslim edilene kadar gecerlidir', style: const pw.TextStyle(fontSize: 7))),
          ] else if (isDelivery) ...[
            pw.Center(child: pw.Text('TESLIMAT TAMAMLANDI', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold))),
            pw.Center(child: pw.Text('Adres QR erisimi kapatildi.', style: const pw.TextStyle(fontSize: 8))),
          ],
          pw.SizedBox(height: 12),
          pw.Center(child: pw.Text('Wafflecim ile afiyet olsun!', style: const pw.TextStyle(fontSize: 8))),
        ],
      ),
    );

    await Printing.layoutPdf(
      name: 'wafflecim-siparis-${order['order_number'] ?? 'fis'}.pdf',
      onLayout: (_) async => document.save(),
    );
  }

  static pw.Widget _line(String label, String value, {bool bold = false}) {
    final style = pw.TextStyle(fontSize: bold ? 10 : 8, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal);
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        children: [
          pw.Expanded(child: pw.Text(label, style: style)),
          pw.Text(value, style: style),
        ],
      ),
    );
  }

  static String _money(dynamic value) =>
      ((value as num?)?.toDouble() ?? 0).toStringAsFixed(2);

  static String _date(dynamic value) {
    if (value == null) return '-';
    final parsed = DateTime.tryParse(value.toString())?.toLocal();
    if (parsed == null) return value.toString();
    return '${parsed.day.toString().padLeft(2, '0')}.${parsed.month.toString().padLeft(2, '0')}.${parsed.year} '
        '${parsed.hour.toString().padLeft(2, '0')}:${parsed.minute.toString().padLeft(2, '0')}';
  }

  static String _paymentLabel(String? value) => switch (value) {
        'cash' => 'Kapida nakit',
        'card' => 'Kart',
        null || '' => 'Belirtilmedi',
        _ => value,
      };

  static List<String> _options(Map<String, dynamic> item) {
    for (final key in const ['options_snapshot', 'selected_options_snapshot', 'selected_options', 'option_labels']) {
      dynamic value = item[key];
      if (value == null) continue;
      if (value is String) {
        try {
          value = jsonDecode(value);
        } catch (_) {
          if (value.trim().isNotEmpty) return [value.trim()];
          continue;
        }
      }
      if (value is List) {
        return value.map((entry) {
          if (entry is Map) {
            final label = entry['label'] ?? entry['name'] ?? entry['title'];
            final price = entry['extra_price'] ?? entry['price'];
            if (label == null) return '';
            final amount = price is num ? price : num.tryParse('$price');
            return amount != null && amount > 0
                ? '$label (+${amount.toStringAsFixed(2)} TL)'
                : label.toString();
          }
          return entry.toString();
        }).where((entry) => entry.isNotEmpty).toList();
      }
      if (value is Map) {
        return value.entries.map((entry) => '${entry.key}: ${entry.value}').toList();
      }
    }
    return const [];
  }

  static String _printable(String value) => value
      .replaceAll('ğ', 'g').replaceAll('Ğ', 'G')
      .replaceAll('ü', 'u').replaceAll('Ü', 'U')
      .replaceAll('ş', 's').replaceAll('Ş', 'S')
      .replaceAll('ı', 'i').replaceAll('İ', 'I')
      .replaceAll('ö', 'o').replaceAll('Ö', 'O')
      .replaceAll('ç', 'c').replaceAll('Ç', 'C');
}
