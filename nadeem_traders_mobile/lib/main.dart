import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'constants/app_theme.dart';
import 'screens/home_screen.dart';
import 'services/auto_sync_service.dart';
import 'services/local_db_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize SQLite factory for Web and Desktop
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWebNoWebWorker;
  } else if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  // Hook database mutations to automatic background sync
  LocalDbService.instance.onDataChanged = () {
    AutoSyncService.instance.trigger();
  };

  runApp(const NadeemTradersMobileApp());
}

class NadeemTradersMobileApp extends StatelessWidget {
  const NadeemTradersMobileApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      scaffoldMessengerKey: AutoSyncService.instance.scaffoldMessengerKey,
      title: 'Nadeem Traders',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const HomeScreen(),
    );
  }
}
