extension Greeting on DateTime {
  ({String text, DateTime nextChange}) get greeting {
    final now = toLocal();
    final (text, endHour) = switch (now.hour) {
      < 5 => ('夜深了', 5),
      < 9 => ('早上好', 9),
      < 12 => ('上午好', 12),
      < 13 => ('中午好', 13),
      < 18 => ('下午好', 18),
      < 23 => ('晚上好', 23),
      _ => ('夜深了', 24 + 5),
    };
    return (
      text: text,
      nextChange: DateTime(now.year, now.month, now.day, endHour),
    );
  }
}
