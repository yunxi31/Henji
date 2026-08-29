/// 中式日期格式化工具（PRD：中文年月、星期、时钟方框排版）。
class ChineseDateUtils {
  ChineseDateUtils._();

  static const List<String> _digits = [
    '零', '一', '二', '三', '四', '五', '六', '七', '八', '九',
  ];

  static const List<String> _weekdays = [
    '周一', '周二', '周三', '周四', '周五', '周六', '周日',
  ];

  static const List<String> _months = [
    '一月', '二月', '三月', '四月', '五月', '六月',
    '七月', '八月', '九月', '十月', '十一月', '十二月',
  ];

  /// `29` → 首页超大日期数字。
  static String dayNumber(DateTime date) => date.day.toString();

  /// `八月 ｜ 周六`（首页日历看板副标题）。
  static String monthAndWeekday(DateTime date) =>
      '${_months[date.month - 1]} ｜ ${weekday(date)}';

  /// `八月`。
  static String month(DateTime date) => _months[date.month - 1];

  /// `周六`。
  static String weekday(DateTime date) => _weekdays[date.weekday - 1];

  /// `2026` → `二零二六`。
  static String yearInChinese(int year) {
    final digits =
        year.toString().split('').map((c) => _digits[int.parse(c)]).join();
    return digits;
  }

  /// `二 零 二 六 年`（详情页头横线下的年份，带间隔空格）。
  static String spacedYearInChinese(DateTime date) =>
      '${yearInChinese(date.year).split('').join(' ')} 年';

  /// `23:53`（时钟方框）。
  static String clockTime(DateTime date) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(date.hour)}:${two(date.minute)}';
  }

  /// `12:17`（时间轴元数据列）。
  static String shortTime(DateTime date) => clockTime(date);

  /// `◆ 二零二六年 八月 ◆`（日记流月份分组标头）。
  static String monthGroupHeader(DateTime date) =>
      '◆ ${yearInChinese(date.year)}年 ${_months[date.month - 1]} ◆';

  /// `2026-08-29`（机器可读日期键，用于分组/「历史上的今天」匹配）。
  static String dateKey(DateTime date) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)}';
  }

  /// 「历史上的今天」：忽略年份的同月同日匹配。
  static bool isSameMonthDay(DateTime a, DateTime b) =>
      a.month == b.month && a.day == b.day;
}
