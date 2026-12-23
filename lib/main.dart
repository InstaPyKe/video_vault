import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/app.dart';
import 'services/ads_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Set system UI navigation bar & status bar overlay style for dark theme
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF151D30),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Initialize Google Mobile Ads safely
  await AdsService.instance.initialize();

  runApp(const VideoVaultApp());
}
