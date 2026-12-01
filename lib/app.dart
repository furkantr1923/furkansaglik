import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/db/app_database.dart';
import 'core/services/services.dart';
import 'core/state/app_state.dart';
import 'core/theme/app_theme.dart';
import 'features/startup/startup_flow.dart';

/// Kök widget. Veritabanı açılışı başlangıç akışında (StartupFlow) yapılır;
/// burada yalnızca açıldıktan sonra kurulan sağlayıcılar yönetilir.
class FurkanSaglikApp extends StatefulWidget {
  const FurkanSaglikApp({super.key, this.databaseOverride});
  final AppDatabase? databaseOverride;

  @override
  State<FurkanSaglikApp> createState() => _FurkanSaglikAppState();
}

class _FurkanSaglikAppState extends State<FurkanSaglikApp> {
  AppState? _state;
  Services? _services;

  void _onReady(AppState state, Services services) => setState(() {
        _state = state;
        _services = services;
      });

  @override
  Widget build(BuildContext context) {
    if (_state == null) {
      // Veritabanı hazır olana kadar yalnızca açılış ekranı
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'FURKAN SAĞLIK MERKEZİ',
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        locale: const Locale('tr', 'TR'),
        supportedLocales: const [Locale('tr', 'TR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: StartupFlow(onReady: _onReady, databaseOverride: widget.databaseOverride),
      );
    }
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _state!),
        Provider.value(value: _services!),
        ChangeNotifierProvider.value(value: _services!.tts),
        ChangeNotifierProvider.value(value: _services!.stt),
      ],
      child: Consumer<AppState>(
        builder: (context, st, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'FURKAN SAĞLIK MERKEZİ',
          theme: AppTheme.light(highContrast: st.elderlyMode),
          darkTheme: AppTheme.dark(highContrast: st.elderlyMode),
          themeMode: st.themeMode,
          locale: const Locale('tr', 'TR'),
          supportedLocales: const [Locale('tr', 'TR')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            final scale = st.elderlyMode ? 1.3 : 1.0;
            return MediaQuery(
              data: mq.copyWith(textScaler: TextScaler.linear((mq.textScaler.scale(14) / 14 * scale).clamp(1.0, 1.8))),
              child: child!,
            );
          },
          home: const PostStartupRouter(),
        ),
      ),
    );
  }
}
