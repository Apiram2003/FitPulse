import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Inter manifest matches the four bundled static TrueType weights',
    () async {
      final manifest =
          jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
      final inter = manifest.singleWhere((entry) => entry['family'] == 'Inter');
      final fonts = inter['fonts'] as List;
      const weights = {
        'Regular': 400,
        'Medium': 500,
        'SemiBold': 600,
        'Bold': 700,
      };
      expect(fonts, hasLength(weights.length));

      for (final entry in weights.entries) {
        final path = 'assets/fonts/Inter-${entry.key}.ttf';
        final font = fonts.singleWhere((item) => item['asset'] == path);
        expect(font['weight'], entry.value, reason: path);
        final data = await rootBundle.load(path);
        expect(data.getUint32(0), 0x00010000, reason: path);

        // TrueType table directory starts after the 12-byte offset table.
        final tables = <String, int>{};
        for (var i = 0; i < data.getUint16(4); i++) {
          final offset = 12 + 16 * i;
          final tag = ascii.decode(
            data.buffer.asUint8List(data.offsetInBytes + offset, 4),
          );
          tables[tag] = data.getUint32(offset + 8);
        }
        expect(tables.containsKey('fvar'), isFalse, reason: path);
        // OS/2.usWeightClass is four bytes into the table.
        expect(data.getUint16(tables['OS/2']! + 4), entry.value, reason: path);
      }
    },
  );
}
