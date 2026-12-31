import 'package:intl/intl.dart';

final _lira = NumberFormat('#,##0.00', 'tr_TR');

String formatLira(num amount) => '${_lira.format(amount)} ₺';
