import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters.dart';
import '../../state/app_providers.dart';

/// P16 保存成功与撤销：全局浮层，5 秒倒计时，可撤销或进入详情。
///
/// 浮层挂在 MaterialApp.builder 之上，处于 Navigator 外层，
/// 因此跳转通过外部注入的 [onOpen] 完成，不依赖 context。
class UndoToastOverlay extends ConsumerStatefulWidget {
  final ValueChanged<String> onOpen;

  const UndoToastOverlay({super.key, required this.onOpen});

  @override
  ConsumerState<UndoToastOverlay> createState() => _UndoToastOverlayState();
}

class _UndoToastOverlayState extends ConsumerState<UndoToastOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        ref.read(undoProvider.notifier).state = const UndoState();
      }
    });

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  Future<void> _undo(UndoState state) async {
    final record = state.record;
    if (record == null) return;
    await ref.read(repositoryProvider).deleteTransaction(record.id);
    if (!mounted) return;
    ref.read(undoProvider.notifier).state = const UndoState();
  }

  @override
  Widget build(BuildContext context) {
    final undo = ref.watch(undoProvider);

    ref.listen<UndoState>(undoProvider, (previous, next) {
      if (next.isActive && (previous?.record?.id != next.record?.id)) {
        _progress.forward(from: 0);
      }
    });

    if (!undo.isActive) return const SizedBox.shrink();

    final record = undo.record!;
    final categoryName = undo.category?.name ?? '流水';
    final amount =
        formatSignedCents(record.amountCents, isExpense: record.isExpense);

    return Positioned(
      left: 14,
      right: 14,
      bottom: 74 + MediaQuery.of(context).viewPadding.bottom,
      child: Material(
        color: Colors.transparent,
        child: GestureDetector(
          onTap: () {
            ref.read(undoProvider.notifier).state = const UndoState();
            widget.onOpen(record.id);
          },
          child: Container(
            padding: const EdgeInsets.fromLTRB(13, 11, 13, 16),
            decoration: BoxDecoration(
              color: const Color(0xFF18212F),
              borderRadius: BorderRadius.circular(13),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.22),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Icon(Icons.check_circle,
                        size: 18, color: Color(0xFF7DD3A0)),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '已保存 · $categoryName $amount',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            '5 秒内可撤销',
                            style: TextStyle(
                                fontSize: 10, color: Color(0xFFAAB5C6)),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => _undo(undo),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF8FB0FF),
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        textStyle: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      child: const Text('撤销'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: SizedBox(
                    height: 2,
                    child: AnimatedBuilder(
                      animation: _progress,
                      builder: (context, _) {
                        return LinearProgressIndicator(
                          value: 1 - _progress.value,
                          minHeight: 2,
                          backgroundColor: const Color(0xFF3A465B),
                          valueColor:
                              const AlwaysStoppedAnimation(Color(0xFF8FB0FF)),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
