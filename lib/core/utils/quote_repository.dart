import 'dart:math';

/// 离线一言金句库（PRD 2.2.1：首页每日一言卡片，支持离线内置语录）。
///
/// 扩展方式：直接向 [quotes] 追加即可；未来可由 extra_data 承载
/// 用户自定义金句或远程语料包。
class QuoteRepository {
  QuoteRepository._();

  static const List<({String text, String source})> quotes = [
    (text: '生活中不是缺少美，而是缺少发现美的眼睛。', source: '罗丹'),
    (text: '吾生也有涯，而知也无涯。', source: '庄子'),
    (text: '纸上得来终觉浅，绝知此事要躬行。', source: '陆游'),
    (text: '你的时间有限，不要浪费在重复别人的生活上。', source: '史蒂夫·乔布斯'),
    (text: '博学之，审问之，慎思之，明辨之，笃行之。', source: '《中庸》'),
    (text: '我们把世界看错了，反说它欺骗我们。', source: '泰戈尔'),
    (text: '千里之行，始于足下。', source: '老子'),
    (text: '凡是过往，皆为序章。', source: '莎士比亚'),
    (text: '路漫漫其修远兮，吾将上下而求索。', source: '屈原'),
    (text: '简朴的生活、高贵的灵魂，是人生的至高境界。', source: '杨绛'),
    (text: '黑夜无论怎样悠长，白昼总会到来。', source: '莎士比亚'),
    (text: '知之者不如好之者，好之者不如乐之者。', source: '孔子'),
    (text: '你必须只有内心丰富，才能摆脱这些生活表面的相似。', source: '王朔'),
    (text: '种一棵树最好的时间是十年前，其次是现在。', source: '谚语'),
    (text: '山重水复疑无路，柳暗花明又一村。', source: '陆游'),
    (text: '心之何如，有似万丈迷津，遥亘千里，其中并无舟子可以渡人，除了自渡。', source: '三毛'),
    (text: '生活不可能像你想象得那么好，但也不会像你想象得那么糟。', source: '莫泊桑'),
    (text: '逝者如斯夫，不舍昼夜。', source: '孔子'),
    (text: '我从来不曾有过幸运，将来也永远不指望幸运。', source: '居里夫人'),
    (text: '行到水穷处，坐看云起时。', source: '王维'),
  ];

  /// 按日期稳定取一言：同一天始终同一句，无需存储。
  static ({String text, String source}) dailyQuote(DateTime date) {
    final seed = date.year * 10000 + date.month * 100 + date.day;
    final index = Random(seed).nextInt(quotes.length);
    return quotes[index];
  }
}
