String tranDuration(Duration duration) {
  String twoDigits(int n) => n.toString().padLeft(2, '0');
  final minutes = twoDigits(duration.inMinutes.remainder(60));
  final seconds = twoDigits(duration.inSeconds.remainder(60));
  return "$minutes:$seconds";
}

String tranTime(Duration duration) {
  final str = duration.toString();
  final match = RegExp(
    r'((^0*[1-9]\d*:)?\d{2}:\d{2})',
  ).firstMatch(str)?.group(1);
  return match ?? str;
}

extension RelativeTime on DateTime {
  String timeAgo({DateTime? now}) {
    final date = toLocal();
    final current = (now ?? DateTime.now()).toLocal();
    final elapsed = current.difference(date);
    if (elapsed.inMinutes < 1) return '刚刚';
    if (elapsed.inHours < 1) return '${elapsed.inMinutes}分钟前';
    if (elapsed.inDays < 1) return '${elapsed.inHours}小时前';
    if (elapsed.inDays < 7) return '${elapsed.inDays}天前';

    // 以自然月计算，目标月份没有同一天时取该月最后一天。
    DateTime afterMonths(int count) {
      final month = date.month + count;
      final lastDay = DateTime(date.year, month + 1, 0);
      return date.copyWith(
        year: lastDay.year,
        month: lastDay.month,
        day: date.day.clamp(1, lastDay.day),
      );
    }

    final deadline = afterMonths(3);
    if (current.isAfter(deadline)) return date.toString().substring(0, 16);
    if (current.isAtSameMomentAs(deadline)) return '3个月前';
    if (!current.isBefore(afterMonths(2))) return '2个月前';
    if (!current.isBefore(afterMonths(1))) return '1个月前';
    return const ['一周前', '两周前', '三周前', '四周前'][elapsed.inDays ~/ 7 - 1];
  }
}
