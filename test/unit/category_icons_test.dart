import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/core/constants.dart';
import 'package:tilanqiao/ui/widgets/category_icon.dart';

void main() {
  test('新增的保险 / 话费图标能正确解析', () {
    expect(iconByName('shield'), Icons.shield_outlined);
    expect(iconByName('phone'), Icons.smartphone);
    // 不能落到兜底的 more_horiz，否则两个图标看起来一样。
    expect(iconByName('shield'), isNot(Icons.more_horiz));
    expect(iconByName('phone'), isNot(Icons.more_horiz));
    expect(iconByName('shield'), isNot(iconByName('phone')));
  });

  test('只加了图标，预设分类里没有保险与话费', () {
    final icons = {for (final item in presetCategories) item['icon']};
    expect(icons.contains('shield'), isFalse);
    expect(icons.contains('phone'), isFalse);
  });

  test('新增的红包 / 咖啡豆 / 返现图标能正确解析', () {
    // 红包取实心信封：redeem / card_giftcard 与 gift 撞脸，缩到 24dp 分不出来。
    expect(iconByName('redpacket'), Icons.markunread);
    expect(iconByName('coffee'), Icons.coffee);
    expect(iconByName('cashback'), Icons.currency_exchange);
  });

  test('三个新图标互不相同，也不落到兜底', () {
    final added = ['redpacket', 'coffee', 'cashback'];
    final resolved = {for (final key in added) key: iconByName(key)};

    for (final key in added) {
      expect(
        resolved[key],
        isNot(Icons.more_horiz),
        reason: '$key 落到了兜底图标，用户选了也看不出区别',
      );
    }
    expect(resolved.values.toSet().length, 3, reason: '三个图标必须有区分度');
    // 与既有的 gift 也要区分开：红包和「礼物」是两个不同的分类意象。
    expect(iconByName('redpacket'), isNot(iconByName('gift')));
  });

  test('只加图标，预设分类里没有红包 / 咖啡豆 / 返现', () {
    final icons = {for (final item in presetCategories) item['icon']};
    expect(icons.contains('redpacket'), isFalse);
    expect(icons.contains('coffee'), isFalse);
    expect(icons.contains('cashback'), isFalse);
  });

  test('红包与咖啡豆走自绘，其余仍走 Material', () {
    // 这两枚 Material 没有对应图形（红包只有信封、咖啡豆只有杯子），
    // 由 CategoryIcon 按 24×24 网格自绘；漏掉就会退回信封 / 杯子。
    expect(customDrawnCategoryIcons, contains('redpacket'));
    expect(customDrawnCategoryIcons, contains('coffee'));
    expect(customDrawnCategoryIcons.contains('cashback'), isFalse);
    expect(customDrawnCategoryIcons.contains('gift'), isFalse);
    // 自绘的名字必须仍在图标库里，否则选择器拿不到这一项。
    for (final name in customDrawnCategoryIcons) {
      expect(iconByName(name), isNot(Icons.more_horiz), reason: '$name 不在图标库');
    }
  });
}
