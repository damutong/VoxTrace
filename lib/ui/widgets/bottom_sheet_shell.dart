import 'dart:ui';

import 'package:flutter/material.dart';

import '../../theme/voxtrace_colors.dart';

/// 底部抽屉统一外壳（24px 顶圆角 + 1px 极细上边框 + 36x4 拖拽柄 + 4px 背景模糊）
Future<T?> showVoxTraceBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  final VoxTraceColors colors = context.vtColors;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: colors.sheetBackdrop,
    builder: (BuildContext sheetContext) {
      return BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
        child: BottomSheetShell(
          child: builder(sheetContext),
        ),
      );
    },
  );
}

class BottomSheetShell extends StatelessWidget {
  const BottomSheetShell({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final VoxTraceColors colors = context.vtColors;
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final double maxSheetHeight = MediaQuery.sizeOf(context).height * 0.88;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxSheetHeight),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: colors.bgCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(
            top: BorderSide(color: colors.borderCard, width: 1),
          ),
        ),
        padding: EdgeInsets.fromLTRB(20, 12, 20, 22 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: colors.borderCard,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
