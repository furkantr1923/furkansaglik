import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = 'tr_TR';
  await initializeDateFormatting('tr_TR');
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);

  // Hata günlüklerine hassas sağlık verisi yazılmaz: yalnızca hata türü kaydedilir.
  FlutterError.onError = (details) {
    FlutterError.presentError(FlutterErrorDetails(exception: details.exception.runtimeType, library: details.library, silent: details.silent));
  };

  runZonedGuarded(() => runApp(const FurkanSaglikApp()), (error, stack) {
    debugPrint('Beklenmeyen hata: ${error.runtimeType}');
  });
}
