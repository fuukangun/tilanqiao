import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/core/constants.dart';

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
}
