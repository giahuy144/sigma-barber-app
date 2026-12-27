import 'package:intl/intl.dart';

String formatVnd(int amount) =>
    '${NumberFormat.decimalPattern('vi_VN').format(amount)} đ';

String formatDate(DateTime date) => DateFormat('dd/MM/yyyy').format(date);

String formatTime(DateTime time) => DateFormat('HH:mm').format(time);
