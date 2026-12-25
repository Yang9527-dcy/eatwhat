import '../models/daily_models.dart';

String _two(int value) => value.toString().padLeft(2, '0');

String dateKey(DateTime date) =>
    '${date.year}-${_two(date.month)}-${_two(date.day)}';

String clockLabel(DateTime date) => '${_two(date.hour)}:${_two(date.minute)}';

String monthDay(DateTime date) => '${date.month}月${date.day}日';

String weekdayCN(DateTime date) {
  const names = ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'];
  return names[(date.weekday - 1).clamp(0, 6)];
}

String englishWeekday(DateTime date) {
  const names = [
    'MONDAY',
    'TUESDAY',
    'WEDNESDAY',
    'THURSDAY',
    'FRIDAY',
    'SATURDAY',
    'SUNDAY',
  ];
  return names[(date.weekday - 1).clamp(0, 6)];
}

String englishMonth(DateTime date) {
  const names = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];
  return names[(date.month - 1).clamp(0, 11)];
}

String fullDateLabel(DateTime date) =>
    '${date.year}年${date.month}月${date.day}日 · ${weekdayCN(date)}';

String greetingForHour(int hour) {
  if (hour >= 5 && hour < 11) return '早安，从一顿好饭开始。';
  if (hour >= 11 && hour < 14) return '午安，记得好好吃饭。';
  if (hour >= 14 && hour < 18) return '午后好，给忙碌留一点空白。';
  if (hour >= 18 && hour < 23) return '晚上好，今天也辛苦啦。';
  return '夜深了，记得温柔待自己。';
}

MealPeriod periodForHour(int hour) {
  if (hour >= 5 && hour < 10) return MealPeriod.breakfast;
  if (hour >= 10 && hour < 14) return MealPeriod.lunch;
  if (hour >= 14 && hour < 17) return MealPeriod.tea;
  if (hour >= 17 && hour < 21) return MealPeriod.dinner;
  return MealPeriod.lateNight;
}

String entryDayLabel(DateTime date, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return '今天';
  if (diff == 1) return '昨天';
  if (date.year == now.year) return monthDay(date);
  return '${date.year}年${monthDay(date)}';
}

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
