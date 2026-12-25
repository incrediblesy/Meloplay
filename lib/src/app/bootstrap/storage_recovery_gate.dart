import 'dart:async';

import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/widgets/app_state_views.dart';

/// Mounts the main app only after storage recovery succeeds.
class StorageRecoveryGate extends StatefulWidget {
  const StorageRecoveryGate({
    required this.recover,
    required this.app,
    super.key,
  });

  final Future<void> Function() recover;
  final Widget app;

  @override
  State<StorageRecoveryGate> createState() => _StorageRecoveryGateState();
}

class _StorageRecoveryGateState extends State<StorageRecoveryGate> {
  bool _recovering = true;
  bool _recovered = false;

  @override
  void initState() {
    super.initState();
    unawaited(_recover());
  }

  Future<void> _recover() async {
    final recover = widget.recover;
    try {
      await recover();
      if (!mounted) return;
      setState(() => _recovered = true);
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'StartupStorageRecovery',
        ),
      );
      if (!mounted) return;
      setState(() => _recovering = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_recovered) return widget.app;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        AppLocalizations.fallbackCupertinoDelegate,
      ],
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Builder(
                builder: (context) {
                  if (_recovering) return const AppLoadingView();
                  final l10n = AppLocalizations.of(context);
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.tr('storageRecoveryRequired'),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton(
                        onPressed: () {
                          if (_recovering) return;
                          setState(() => _recovering = true);
                          unawaited(_recover());
                        },
                        child: Text(l10n.tr('retry')),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
