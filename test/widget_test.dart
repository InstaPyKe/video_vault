import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:video_vault/app/theme.dart';
import 'package:video_vault/providers/download_provider.dart';
import 'package:video_vault/providers/library_provider.dart';
import 'package:video_vault/providers/settings_provider.dart';
import 'package:video_vault/screens/animated_splash_screen.dart';
import 'package:video_vault/screens/home_screen.dart';
import 'package:video_vault/services/support_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HomeScreen renders VideoVault branding, download controls, and Chat With Us', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => DownloadProvider()),
          ChangeNotifierProvider(create: (_) => LibraryProvider()),
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: HomeScreen(
            onNavigateToDownloads: () {},
            onNavigateToLibrary: () {},
          ),
        ),
      ),
    );

    // Verify brand title
    expect(find.text('VIDEO VAULT STUDIO'), findsAtLeastNWidgets(1));

    // Verify headline
    expect(find.textContaining('Download Any Video'), findsOneWidget);

    // Verify URL input hint
    expect(find.byType(TextField), findsWidgets);

    // Verify download action button
    expect(find.textContaining('Download Video'), findsOneWidget);

    // Verify format badges
    expect(find.text('MP4'), findsAtLeastNWidgets(1));
    expect(find.text('WEBM'), findsAtLeastNWidgets(1));

    // Verify Chat With Us support presence
    expect(find.textContaining('Chat With Us • 0758716026'), findsOneWidget);
  });

  testWidgets('AnimatedSplashScreen renders live wallpaper title and actions', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AnimatedSplashScreen()));

    // Verify brand typography and action button
    expect(find.text('VIDEO VAULT\nSTUDIO'), findsOneWidget);
    expect(find.text('ENTER STUDIO'), findsOneWidget);
  });

  testWidgets('SupportService provides contact 0758716026 and chat options', (
    WidgetTester tester,
  ) async {
    expect(SupportService.rawNumber, '0758716026');
    expect(SupportService.internationalNumber, '+254758716026');

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => SupportService.instance.showChatBottomSheet(context),
              child: const Text('Open Support'),
            ),
          ),
        ),
      ),
    );

    // Tap to open bottom sheet
    await tester.tap(find.text('Open Support'));
    await tester.pumpAndSettle();

    // Verify chat bottom sheet content
    expect(find.text('Chat With Us'), findsOneWidget);
    expect(find.text('0758716026'), findsOneWidget);
    expect(find.text('Chat on WhatsApp'), findsOneWidget);
    expect(find.text('Send SMS'), findsOneWidget);
    expect(find.text('Call Support'), findsOneWidget);
  });
}

