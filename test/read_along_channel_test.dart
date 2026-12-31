import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:read_story/read_along_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('scores platform text in Dart and ignores text from before a reset',
      () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    Completer<void>? hold;
    messenger.setMockMethodCallHandler(
        const MethodChannel('read_along/methods'), (_) async => hold?.future);
    late MockStreamHandlerEventSink sink;
    messenger.setMockStreamHandler(const EventChannel('read_along/events'),
        MockStreamHandler.inline(onListen: (_, s) => sink = s));

    final events = <Map<String, dynamic>>[];
    final sub = ReadAlongChannel.scores().listen(events.add);
    await ReadAlongChannel.setTargetWords(['रामः', 'वनम्'], mode: 'sentence');

    Future<List> send(Map<String, Object?> e) async {
      sink.success(e);
      await pumpEventQueue();
      return events.last['scores'] as List;
    }

    expect(await send({'rms': 0.1, 'recognized': 'रामःवनं'}), [1, 1]);
    expect(await send({'rms': 0.1, 'recognized': ''}), isEmpty);
    expect(await send({'rms': 0.1}), isEmpty);
    expect(events.last['rms'], 0.1);

    hold = Completer();
    final clearing = ReadAlongChannel.clearBuffer();
    expect(await send({'rms': 0.1, 'recognized': 'रामःवनं'}), isEmpty);
    hold.complete();
    await clearing;
    expect((await send({'rms': 0.1, 'recognized': 'रामः'})).first, 1);
    await sub.cancel();
  });
}
