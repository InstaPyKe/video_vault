import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/download_provider.dart';
import '../providers/library_provider.dart';
import '../providers/settings_provider.dart';
import '../screens/animated_splash_screen.dart';
import 'theme.dart';

class VideoVaultApp extends StatelessWidget {
  const VideoVaultApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => DownloadProvider()),
        ChangeNotifierProvider(create: (_) => LibraryProvider()),
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
      ],
      child: MaterialApp(
        title: 'Video Vault Studio',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: const AnimatedSplashScreen(),
      ),
    );
  }
}

