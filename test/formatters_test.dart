import 'package:flutter_test/flutter_test.dart';
import 'package:video_vault/utils/formatters.dart';

void main() {
  group('Formatters', () {
    test('formatBytes formats file sizes correctly', () {
      expect(Formatters.formatBytes(0), '0 B');
      expect(Formatters.formatBytes(500), '500 B');
      expect(Formatters.formatBytes(1024), '1.00 KB');
      expect(Formatters.formatBytes(1048576), '1.00 MB');
      expect(Formatters.formatBytes(15728640), '15.0 MB');
      expect(Formatters.formatBytes(1073741824), '1.00 GB');
    });

    test('formatDuration formats MM:SS and HH:MM:SS', () {
      expect(Formatters.formatDuration(Duration.zero), '00:00');
      expect(
        Formatters.formatDuration(const Duration(minutes: 3, seconds: 24)),
        '03:24',
      );
      expect(
        Formatters.formatDuration(
          const Duration(hours: 1, minutes: 12, seconds: 5),
        ),
        '01:12:05',
      );
    });

    test('formatSpeed formats bytes per second', () {
      expect(Formatters.formatSpeed(0), '0 KB/s');
      expect(Formatters.formatSpeed(512 * 1024), '512.0 KB/s');
      expect(Formatters.formatSpeed(2 * 1024 * 1024), '2.00 MB/s');
    });

    test('formatEta formats estimated remaining time', () {
      expect(Formatters.formatEta(const Duration(seconds: 45)), '45s left');
      expect(
        Formatters.formatEta(const Duration(minutes: 2, seconds: 15)),
        '2m 15s left',
      );
      expect(
        Formatters.formatEta(const Duration(hours: 1, minutes: 10, seconds: 0)),
        '1h 10m left',
      );
    });
  });
}
