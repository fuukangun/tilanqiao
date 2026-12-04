import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/core/pet_widget.dart';

void main() {
  group('resolvePetStage 阶段边界', () {
    test('未设置预算或额度为 0 → unset', () {
      expect(resolvePetStage(budgetCents: null, usedCents: 1200),
          PetStage.unset);
      expect(resolvePetStage(budgetCents: 0, usedCents: 1200), PetStage.unset);
      expect(resolvePetStage(budgetCents: -1, usedCents: 1200), PetStage.unset);
    });

    test('已用为 0 单独成档（slim）', () {
      expect(resolvePetStage(budgetCents: 300000, usedCents: 0), PetStage.slim);
      // 已用为负也归到 slim，不出现负阶段
      expect(resolvePetStage(budgetCents: 300000, usedCents: -500),
          PetStage.slim);
    });

    test('25% 边界：25% 落 soft，25.1% 落 round', () {
      expect(resolvePetStage(budgetCents: 100000, usedCents: 25000),
          PetStage.soft);
      expect(resolvePetStage(budgetCents: 100000, usedCents: 25001),
          PetStage.round);
    });

    test('50% 边界：50% 落 round，50.1% 落 chubby', () {
      expect(resolvePetStage(budgetCents: 100000, usedCents: 50000),
          PetStage.round);
      expect(resolvePetStage(budgetCents: 100000, usedCents: 50001),
          PetStage.chubby);
    });

    test('75% 边界：75% 落 chubby，75.1% 落 limit', () {
      expect(resolvePetStage(budgetCents: 100000, usedCents: 75000),
          PetStage.chubby);
      expect(resolvePetStage(budgetCents: 100000, usedCents: 75001),
          PetStage.limit);
    });

    test('100% 边界：100% 落 limit，超 1 分即 burst', () {
      expect(resolvePetStage(budgetCents: 100000, usedCents: 100000),
          PetStage.limit);
      expect(resolvePetStage(budgetCents: 100000, usedCents: 100001),
          PetStage.burst);
    });

    test('典型值：38.6% 落 round', () {
      expect(resolvePetStage(budgetCents: 300000, usedCents: 115800),
          PetStage.round);
    });
  });

  group('petWeightGrams 体重映射', () {
    test('0% → 4.0kg，100% → 8.5kg', () {
      expect(petWeightGrams(budgetCents: 300000, usedCents: 0), 4000);
      expect(petWeightGrams(budgetCents: 300000, usedCents: 300000), 8500);
    });

    test('39% → 5755g', () {
      // 4000 + 4500 * 0.39 = 5755
      expect(petWeightGrams(budgetCents: 100000, usedCents: 39000), 5755);
    });

    test('超过 100% 不再增重', () {
      expect(petWeightGrams(budgetCents: 100000, usedCents: 150000), 8500);
    });

    test('未设置 → 4.0kg', () {
      expect(petWeightGrams(budgetCents: null, usedCents: 5000), 4000);
    });

    test('体重文案统一一位小数', () {
      expect(petWeightText(5755), '5.8kg'); // 5.755 四舍五入到 5.8
      expect(petWeightText(4000), '4.0kg');
      expect(petWeightText(8500), '8.5kg');
    });
  });

  group('颜色与用词按 80% 阈值，与阶段解耦', () {
    test('颜色：79.9% 蓝 / 80% 琥珀 / 100% 琥珀 / 100.1% 红', () {
      expect(petColorTone(0.799), 'blue');
      expect(petColorTone(0.80), 'amber');
      expect(petColorTone(1.0), 'amber');
      expect(petColorTone(1.001), 'red');
    });

    test('用词：79.9% 还剩 / 80% 只剩', () {
      expect(petRemainLabel(0.799), '还剩');
      expect(petRemainLabel(0.80), '只剩');
    });

    test('阶段 4 内部（75%–100%）会有一次变色与换词', () {
      // 75% 落 chubby（左开右闭），75.1% 起才进 limit；
      // 而 limit 内部 75.1%–79.9% 是蓝色「还剩」，80% 起转琥珀「只剩」。
      expect(resolvePetStage(budgetCents: 100000, usedCents: 75000),
          PetStage.chubby);
      expect(resolvePetStage(budgetCents: 100000, usedCents: 75100),
          PetStage.limit);
      expect(resolvePetStage(budgetCents: 100000, usedCents: 80000),
          PetStage.limit);
      expect(petColorTone(0.751), 'blue');
      expect(petRemainLabel(0.751), '还剩');
      expect(petColorTone(0.75), 'blue');
      expect(petColorTone(0.80), 'amber');
    });
  });

  group('文案', () {
    test('主文案按阶段取，撑爆可切温和风格', () {
      expect(petTitle(PetStage.slim), '粮仓满仓');
      expect(petTitle(PetStage.limit), '最后一粒粮');
      expect(petTitle(PetStage.burst), '橘座撑爆了');
      expect(petTitle(PetStage.burst, gentle: true), '橘座吃撑了');
    });

    test('温和风格不影响 0–4 档', () {
      for (final stage in [
        PetStage.slim,
        PetStage.soft,
        PetStage.round,
        PetStage.chubby,
        PetStage.limit,
      ]) {
        expect(petTitle(stage, gentle: true), petTitle(stage));
      }
    });

    test('4×2 副文案：常规档带用词前缀，撑爆带天数', () {
      expect(
        petSubCopy(
          stage: PetStage.round,
          ratio: 0.386,
          amountText: '¥1,842.00',
        ),
        '还剩 ¥1,842.00',
      );
      expect(
        petSubCopy(
          stage: PetStage.burst,
          ratio: 1.04,
          amountText: '¥120.00',
          daysLeft: 27,
        ),
        '超支 ¥120.00 · 距投胎 27 天',
      );
      expect(
        petSubCopy(
          stage: PetStage.burst,
          ratio: 1.04,
          amountText: '¥120.00',
          daysLeft: 0,
        ),
        '超支 ¥120.00 · 今天投胎',
      );
      expect(
        petSubCopy(
          stage: PetStage.burst,
          ratio: 1.04,
          amountText: '¥120.00',
          daysLeft: 27,
          gentle: true,
        ),
        '超支 ¥120.00 · 下月再战',
      );
    });

    test('隐藏金额时只替换副文案里的金额，前缀与天数保留', () {
      expect(
        petSubCopy(
          stage: PetStage.round,
          ratio: 0.386,
          amountText: '¥1,842.00',
          amountHidden: true,
        ),
        '还剩 ¥•••',
      );
      expect(
        petSubCopy(
          stage: PetStage.limit,
          ratio: 0.9,
          amountText: '¥300.00',
          amountHidden: true,
        ),
        '只剩 ¥•••',
      );
      // 天数不是金额，藏起来会让用户看不懂现在是什么状态
      expect(
        petSubCopy(
          stage: PetStage.burst,
          ratio: 1.04,
          amountText: '¥120.00',
          daysLeft: 27,
          amountHidden: true,
        ),
        '超支 ¥••• · 距投胎 27 天',
      );
      // 未设置态本来就没有金额，隐藏开关不该把引导语也吃掉
      expect(
        petSubCopy(
          stage: PetStage.unset,
          ratio: 0,
          amountText: '¥0.00',
          amountHidden: true,
        ),
        '点我开始投喂',
      );
    });
  });

  group('2×2 金额行', () {
    test('常规档：整数、无小数位', () {
      expect(
        petCompactAmount(
            stage: PetStage.round, budgetCents: 300000, usedCents: 115800),
        '¥1,842',
      );
      expect(
        petCompactTag(stage: PetStage.round, ratio: 0.386),
        '还剩',
      );
    });

    test('80% 起前缀改「只剩」', () {
      expect(petCompactTag(stage: PetStage.limit, ratio: 0.80), '只剩');
      expect(petCompactTag(stage: PetStage.limit, ratio: 0.79), '还剩');
    });

    test('撑爆：超支金额', () {
      // 预算 ¥3,000，已用 ¥3,120 → 超支 ¥120
      expect(
        petCompactAmount(
            stage: PetStage.burst, budgetCents: 300000, usedCents: 312000),
        '¥120',
      );
      expect(petCompactTag(stage: PetStage.burst, ratio: 1.004), '超支');
    });

    test('未设置：显示引导语，前缀为空', () {
      expect(
        petCompactAmount(
            stage: PetStage.unset, budgetCents: null, usedCents: 0),
        '点我设置',
      );
      expect(
        petCompactAmount(
            stage: PetStage.unset,
            budgetCents: null,
            usedCents: 0,
            unsetHint: '点我投喂'),
        '点我投喂',
      );
      expect(petCompactTag(stage: PetStage.unset, ratio: 0), '');
    });

    test('隐藏金额：金额打码，前缀保留', () {
      expect(
        petCompactAmount(
            stage: PetStage.round,
            budgetCents: 300000,
            usedCents: 115800,
            amountHidden: true),
        '¥•••',
      );
      expect(petCompactTag(stage: PetStage.round, ratio: 0.386), '还剩');
    });

    test('剩余金额不为负', () {
      expect(
        petCompactAmount(
            stage: PetStage.limit, budgetCents: 300000, usedCents: 300000),
        '¥0',
      );
    });
  });

  group('序列化与天数', () {
    test('阶段索引往返，unset 固定 -1', () {
      expect(petStageToIndex(PetStage.unset), -1);
      expect(petStageToIndex(PetStage.slim), 0);
      expect(petStageToIndex(PetStage.burst), 5);
      for (final stage in PetStage.values) {
        expect(petStageFromIndex(petStageToIndex(stage)), stage);
      }
    });

    test('越界索引夹取，不抛异常', () {
      expect(petStageFromIndex(99), PetStage.burst);
      expect(petStageFromIndex(-5), PetStage.unset);
    });

    test('距月底天数', () {
      // 2026-12 有 31 天
      expect(petDaysLeft(DateTime(2026, 12, 4)), 27);
      expect(petDaysLeft(DateTime(2026, 12, 31)), 0);
      // 2026-02 有 28 天
      expect(petDaysLeft(DateTime(2026, 2, 1)), 27);
    });

    test('百分比文案：向下取整，超支如实显示', () {
      expect(petPercentText(budgetCents: 300000, usedCents: 115800), '38%');
      expect(petPercentText(budgetCents: 300000, usedCents: 312000), '104%');
      expect(petPercentText(budgetCents: null, usedCents: 100), '未设置');
    });
  });
}
