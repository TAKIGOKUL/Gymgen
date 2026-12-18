import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/services/notify_art.dart';

void main() {
  test('draws a 1024x512 picture card', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = Platform.environment['ART_OUT'];
    if (dir != null) {
      for (final f in Directory('assets/fonts').listSync().whereType<File>().where((f) => f.path.contains('Archivo'))) {
        final l = FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        await l.load();
      }
    }
    final bytes = await const NotifyArt('🔥', '5', 'week streak', gym: 'Iron Gym').png();
    expect(bytes.length, greaterThan(1000));
    expect(bytes.sublist(1, 4), 'PNG'.codeUnits);
    if (dir != null) File('$dir/card.png').writeAsBytesSync(bytes);
  });
}
