// Unified ESC/POS printer output; Android CI patches the legacy usb_serial repository URL.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unified_esc_pos_printer/unified_esc_pos_printer.dart';

import '../../core/backend.dart';

abstract final class OrderReceiptPrinter {
  static Future<void> printOrder({
    required BuildContext context,
    required Map<String, dynamic> order,
    required String businessName,
  }) async {
    final selection = await _choosePrinter(context);
    if (selection == null) {
      await _printSystemPdf(order: order, businessName: businessName);
      return;
    }

    final manager = PrinterManager();
    try {
      await manager.connect(selection.device);
      final ticket = await Ticket.create(selection.paperSize);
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

      await ticket.textRaster(
        businessName,
        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
        align: PrintAlign.center,
      );
      await ticket.textRaster(
        'WAFFLECIM SIPARIS FISI',
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        align: PrintAlign.center,
      );
      ticket.separator(char: '=');
      await ticket.textRaster('Siparis: #${order['order_number'] ?? '-'}');
      await ticket.textRaster('Tarih: ${_date(order['created_at'])}');
      await ticket.textRaster('Durum: ${_status(order['status']?.toString())}');
      await ticket.textRaster('Odeme: ${_paymentLabel(order['payment_method']?.toString())}');
      ticket.separator();
      await ticket.textRaster('MUSTERI', style: const TextStyle(fontWeight: FontWeight.bold));
      await ticket.textRaster(_printable(order['customer_name']?.toString() ?? '-'));
      await ticket.textRaster(_printable(order['customer_phone']?.toString() ?? '-'));
      if (isDelivery) {
        await ticket.textRaster('TESLIMAT ADRESI', style: const TextStyle(fontWeight: FontWeight.bold));
        await ticket.textRaster(_printable(order['delivery_address']?.toString() ?? '-'));
        await ticket.textRaster('${order['delivery_district'] ?? ''} / ${order['delivery_city'] ?? ''}');
      } else {
        await ticket.textRaster('Gel-Al siparisi');
      }
      ticket.separator();
      await ticket.textRaster('URUNLER', style: const TextStyle(fontWeight: FontWeight.bold));
      for (final item in items) {
        final quantity = (item['quantity'] as num?)?.toInt() ?? 1;
        final name = _printable(item['product_name']?.toString() ??
            item['name']?.toString() ?? 'Urun');
        await ticket.textRaster('$quantity x $name',
            style: const TextStyle(fontWeight: FontWeight.bold));
        final options = _options(item);
        for (final option in options) {
          await ticket.textRaster('  - $option');
        }
        final unitPrice = (item['unit_price'] as num?)?.toDouble() ??
            (item['price'] as num?)?.toDouble() ?? 0;
        await ticket.textRaster(
          '  ${unitPrice.toStringAsFixed(2)} TL x $quantity = ${(unitPrice * quantity).toStringAsFixed(2)} TL',
          align: PrintAlign.right,
        );
      }
      ticket.separator();
      await _line(ticket, 'Ara toplam', order['subtotal']);
      await _line(ticket, 'Teslimat', order['delivery_fee']);
      final couponDiscount = (order['coupon_discount'] as num?)?.toDouble() ?? 0;
      if (couponDiscount > 0) {
        await ticket.textRaster('Kupon indirimi: -${couponDiscount.toStringAsFixed(2)} TL');
      }
      final total = (order['total_amount'] as num?)?.toDouble() ??
          (order['total'] as num?)?.toDouble() ?? 0;
      await ticket.textRaster(
        'TOPLAM: ${total.toStringAsFixed(2)} TL',
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
        align: PrintAlign.right,
      );
      if ((order['customer_note']?.toString().trim().isNotEmpty ?? false)) {
        ticket.separator();
        await ticket.textRaster('Musteri notu: ${_printable(order['customer_note'].toString())}');
      }
      if (locationUrl != null) {
        ticket.separator();
        await ticket.textRaster('Adres konumu icin okutun', align: PrintAlign.center);
        ticket.qrcode(locationUrl, align: PrintAlign.center, size: QRSize.size5);
      } else if (isDelivery) {
        await ticket.textRaster('TESLIMAT TAMAMLANDI', align: PrintAlign.center);
      }
      ticket.separator(char: '=');
      await ticket.textRaster('Afiyet olsun!', align: PrintAlign.center);
      ticket.feed(4);
      ticket.cut();
      await manager.printTicket(ticket);
      await manager.disconnect();
    } finally {
      await manager.dispose();
    }
  }

  static Future<_PrinterSelection?> _choosePrinter(BuildContext context) async {
    final preferences = await SharedPreferences.getInstance();
    final savedSelection = _decodeSelection(
      preferences.getString('wafflecim_receipt_printer'),
    );
    final manager = PrinterManager();
    final scan = manager.scanPrinters(timeout: const Duration(seconds: 7));
    final ipController = TextEditingController();
    final portController = TextEditingController(text: '9100');
    var paperSize = savedSelection?.paperSize ?? PaperSize.mm80;
    try {
      final selected = await showDialog<_PrinterSelection>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('Fiş yazıcısı seç'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Bluetooth, BLE, USB ve ağ yazıcıları taranıyor.'),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<PaperSize>(
                      value: paperSize,
                      decoration: const InputDecoration(labelText: 'Kağıt genişliği'),
                      items: const [
                        DropdownMenuItem(value: PaperSize.mm58, child: Text('58 mm')),
                        DropdownMenuItem(value: PaperSize.mm80, child: Text('80 mm')),
                      ],
                      onChanged: (value) {
                        if (value != null) setDialogState(() => paperSize = value);
                      },
                    ),
                    if (savedSelection != null) ...[
                      Card(
                        color: const Color(0xFFF3EAF5),
                        child: ListTile(
                          leading: const Icon(Icons.history_rounded, color: Color(0xFF5C3768)),
                          title: Text('Son kullanılan: ${savedSelection.device.name}'),
                          subtitle: Text(_connectionLabel(savedSelection.device.connectionType)),
                          trailing: const Icon(Icons.arrow_forward_rounded),
                          onTap: () => Navigator.of(dialogContext).pop(
                            _PrinterSelection(savedSelection.device, paperSize),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    FutureBuilder<List<PrinterDevice>>(
                      future: scan,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Padding(
                            padding: EdgeInsets.all(18),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        if (snapshot.hasError) {
                          return Text('Otomatik tarama başarısız: ${snapshot.error}');
                        }
                        final devices = snapshot.data ?? const <PrinterDevice>[];
                        if (devices.isEmpty) {
                          return const Text('Yakında yazıcı bulunamadı. Ağ yazıcısının IP adresini elle girebilirsin.');
                        }
                        return Column(
                          children: devices.map((device) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(_iconFor(device.connectionType)),
                            title: Text(device.name),
                            subtitle: Text(_connectionLabel(device.connectionType)),
                            onTap: () => Navigator.of(dialogContext).pop(
                              _PrinterSelection(device, paperSize),
                            ),
                          )).toList(),
                        );
                      },
                    ),
                    const Divider(height: 24),
                    const Text('Ağ yazıcısını IP ile ekle', style: TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: ipController,
                      onChanged: (_) => setDialogState(() {}),
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(labelText: 'Yazıcı IP adresi', hintText: '192.168.1.100'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: portController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Port', hintText: '9100'),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonal(
                        onPressed: ipController.text.trim().isEmpty ? null : () {
                          final device = NetworkPrinterDevice(
                            name: 'Ağ yazıcısı',
                            host: ipController.text.trim(),
                            port: int.tryParse(portController.text.trim()) ?? 9100,
                          );
                          Navigator.of(dialogContext).pop(_PrinterSelection(device, paperSize));
                        },
                        child: const Text('Bu yazıcıya bağlan'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Sistem yazdırma ekranını aç'),
              ),
            ],
          ),
        ),
      );
      if (selected != null) {
        final config = _encodeSelection(selected);
        if (config != null) {
          await preferences.setString('wafflecim_receipt_printer', jsonEncode(config));
        }
      }
      return selected;
    } finally {
      ipController.dispose();
      portController.dispose();
      await manager.dispose();
    }
  }

  static Map<String, dynamic>? _encodeSelection(_PrinterSelection selection) {
    final device = selection.device;
    final Map<String, dynamic> config;
    if (device is NetworkPrinterDevice) {
      config = {'type': 'network', 'name': device.name, 'host': device.host, 'port': device.port};
    } else if (device is BluetoothPrinterDevice) {
      config = {'type': 'bluetooth', 'name': device.name, 'address': device.address};
    } else if (device is BlePrinterDevice) {
      config = {
        'type': 'ble',
        'name': device.name,
        'deviceId': device.deviceId,
        'serviceUuid': device.serviceUuid,
        'txCharacteristicUuid': device.txCharacteristicUuid,
      };
    } else if (device is UsbPrinterDevice) {
      config = {
        'type': 'usb',
        'name': device.name,
        'identifier': device.identifier,
        'usbPlatform': device.usbPlatform.name,
      };
    } else {
      return null;
    }
    config['paperSize'] = selection.paperSize == PaperSize.mm58 ? 'mm58' : 'mm80';
    return config;
  }

  static _PrinterSelection? _decodeSelection(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final config = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final name = config['name']?.toString() ?? 'Fiş yazıcısı';
      final PrinterDevice device;
      switch (config['type']) {
        case 'network':
          device = NetworkPrinterDevice(
            name: name,
            host: config['host'].toString(),
            port: (config['port'] as num?)?.toInt() ?? 9100,
          );
        case 'bluetooth':
          device = BluetoothPrinterDevice(
            name: name,
            address: config['address'].toString(),
          );
        case 'ble':
          device = BlePrinterDevice(
            name: name,
            deviceId: config['deviceId'].toString(),
            serviceUuid: config['serviceUuid']?.toString(),
            txCharacteristicUuid: config['txCharacteristicUuid']?.toString(),
          );
        case 'usb':
          device = UsbPrinterDevice(
            name: name,
            identifier: config['identifier'].toString(),
            usbPlatform: UsbPlatform.values.firstWhere(
              (value) => value.name == config['usbPlatform'],
              orElse: () => UsbPlatform.android,
            ),
          );
        default:
          return null;
      }
      final paperSize = config['paperSize'] == 'mm58' ? PaperSize.mm58 : PaperSize.mm80;
      return _PrinterSelection(device, paperSize);
    } catch (_) {
      return null;
    }
  }

  static IconData _iconFor(PrinterConnectionType type) => switch (type) {
        PrinterConnectionType.network => Icons.wifi_rounded,
        PrinterConnectionType.bluetooth => Icons.bluetooth_rounded,
        PrinterConnectionType.ble => Icons.bluetooth_connected_rounded,
        PrinterConnectionType.usb => Icons.usb_rounded,
      };

  static String _connectionLabel(PrinterConnectionType type) => switch (type) {
        PrinterConnectionType.network => 'Wi-Fi / Ethernet',
        PrinterConnectionType.bluetooth => 'Bluetooth',
        PrinterConnectionType.ble => 'Bluetooth LE',
        PrinterConnectionType.usb => 'USB / OTG',
      };

  static Future<void> _printSystemPdf({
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
    final regularFont = await PdfGoogleFonts.notoSansRegular();
    final boldFont = await PdfGoogleFonts.notoSansBold();

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.fromLTRB(18, 20, 18, 20),
        theme: pw.ThemeData.withFont(base: regularFont, bold: boldFont),
        build: (context) => [
          pw.Center(child: pw.Text(_printable(businessName),
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold))),
          pw.SizedBox(height: 4),
          pw.Center(child: pw.Text('WAFFLECIM SIPARIS FISI',
              style: const pw.TextStyle(fontSize: 9))),
          pw.Divider(),
          _linePdf('Sipariş', '#${order['order_number'] ?? '-'}'),
          _linePdf('Tarih', _date(order['created_at'])),
          _linePdf('Durum', _status(status)),
          _linePdf('Ödeme', _paymentLabel(order['payment_method']?.toString())),
          pw.Divider(),
          pw.Text('MÜŞTERİ', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9)),
          pw.Text(_printable(order['customer_name']?.toString() ?? '-'), style: const pw.TextStyle(fontSize: 8)),
          pw.Text(_printable(order['customer_phone']?.toString() ?? '-'), style: const pw.TextStyle(fontSize: 8)),
          if (isDelivery) ...[
            pw.SizedBox(height: 5),
            pw.Text('TESLİMAT ADRESİ', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9)),
            pw.Text(_printable(order['delivery_address']?.toString() ?? '-'), style: const pw.TextStyle(fontSize: 8)),
          ] else
            pw.Text('Gel-Al siparişi', style: const pw.TextStyle(fontSize: 8)),
          pw.Divider(),
          pw.Text('ÜRÜNLER', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9)),
          ...items.expand((item) {
            final quantity = (item['quantity'] as num?)?.toInt() ?? 1;
            final name = _printable(item['product_name']?.toString() ?? item['name']?.toString() ?? 'Ürün');
            final unitPrice = (item['unit_price'] as num?)?.toDouble() ??
                (item['price'] as num?)?.toDouble() ?? 0;
            return [
              pw.SizedBox(height: 4),
              pw.Text('$quantity x $name', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
              ..._options(item).map((option) => pw.Text('  - $option', style: const pw.TextStyle(fontSize: 7))),
              _linePdf('  Birim fiyat', '${unitPrice.toStringAsFixed(2)} TL'),
              _linePdf('  Tutar', '${(unitPrice * quantity).toStringAsFixed(2)} TL'),
            ];
          }),
          pw.Divider(),
          _linePdf('Ara toplam', '${_money(order['subtotal'])} TL'),
          _linePdf('Teslimat', '${_money(order['delivery_fee'])} TL'),
          if (((order['coupon_discount'] as num?)?.toDouble() ?? 0) > 0)
            _linePdf('Kupon indirimi', '-${_money(order['coupon_discount'])} TL'),
          pw.Divider(),
          _linePdf('TOPLAM', '${_money(order['total_amount'] ?? order['total'])} TL', bold: true),
          if ((order['customer_note']?.toString().trim().isNotEmpty ?? false)) ...[
            pw.SizedBox(height: 8),
            pw.Text('Müşteri notu: ${_printable(order['customer_note'].toString())}', style: const pw.TextStyle(fontSize: 8)),
          ],
          if (locationUrl != null) ...[
            pw.SizedBox(height: 10),
            pw.Center(child: pw.Text('Adres konumu için okutun', style: const pw.TextStyle(fontSize: 8))),
            pw.Center(child: pw.BarcodeWidget(barcode: pw.Barcode.qrCode(),
                data: locationUrl, width: 112, height: 112, drawText: false)),
          ] else if (isDelivery)
            pw.Center(child: pw.Text('TESLİMAT TAMAMLANDI', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold))),
        ],
      ),
    );
    await Printing.layoutPdf(
      name: 'wafflecim-siparis-${order['order_number'] ?? 'fis'}.pdf',
      onLayout: (_) async => document.save(),
    );
  }

  static Future<void> _line(Ticket ticket, String label, dynamic value) async {
    await ticket.rowRaster([
      PrintRasterColumn(text: label, flex: 2),
      PrintRasterColumn(
        text: '${_money(value)} TL',
        flex: 1,
        align: PrintAlign.right,
      ),
    ]);
  }

  static pw.Widget _linePdf(String label, String value, {bool bold = false}) {
    final style = pw.TextStyle(fontSize: bold ? 10 : 8,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal);
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(children: [
        pw.Expanded(child: pw.Text(label, style: style)),
        pw.Text(value, style: style),
      ]),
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

  static String _status(String? value) => switch (value) {
        'pending' => 'Onay bekliyor',
        'confirmed' => 'Onaylandı',
        'preparing' => 'Hazırlanıyor',
        'ready' => 'Hazır',
        'completed' => 'Tamamlandı',
        'rejected' => 'Reddedildi',
        'cancelled' => 'İptal edildi',
        _ => value ?? '-',
      };

  static String _paymentLabel(String? value) => switch (value) {
        'cash' => 'Kapıda nakit',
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

  static String _printable(String value) => value;
}

class _PrinterSelection {
  const _PrinterSelection(this.device, this.paperSize);
  final PrinterDevice device;
  final PaperSize paperSize;
}

// Android compileSdk 36 compatibility build trigger.
// Rebuild after setting compileSdk 36 on all Android library subprojects.
