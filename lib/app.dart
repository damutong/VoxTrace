import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers/core_providers.dart';
import 'theme/voxtrace_theme.dart';
import 'ui/home/home_screen.dart';
import 'ui/widgets/voxtrace_toast.dart';

class VoxTraceApp extends ConsumerWidget {
  const VoxTraceApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeMode themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: '聆微 VoxTrace',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: VoxTraceTheme.light(),
      darkTheme: VoxTraceTheme.dark(),
      builder: (BuildContext context, Widget? child) {
        return VoxTraceToastOverlay(
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const HomeScreen(),
    );
  }
}
