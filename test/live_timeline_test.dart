import 'package:hottest/src/live_timeline.dart';
import 'package:test/test.dart';

void main() {
  var ms = 0;
  late LiveTimeline timeline;
  setUp(() {
    ms = 0;
    timeline = LiveTimeline(now: () => ms);
  });

  String rail(int slot, {String status = 'idle', int width = 8}) =>
      timeline.render(slot, timeline.tick, width, status).replaceAll(RegExp(r'\x1B\[[0-9;]*m'), '');

  test('50 tests per second keep a thin rail and failures survive bucket aggregation', () {
    for (var i = 0; i < 100; i++) {
      ms = i * 20;
      timeline.start(0, 'parser');
      ms += 19;
      timeline.finish(0, failed: i == 54);
    }
    expect(rail(0), '───┴×──┴');
    ms = 2000;
    expect(timeline.rate(0, timeline.tick), 50);
    expect(rail(0), '──┴×──┴·');
    ms = 14000;
    expect(rail(0, status: 'off', width: 40), ' ' * 40);
    expect(timeline.rate(0, timeline.tick), 0);
  });

  test('an active span becomes thin on completion and expires across ring wrap', () {
    timeline.start(0, 'sync');
    ms = 15000;
    expect(rail(0), '━━━━━━━━');
    expect(timeline.rate(0, timeline.tick), 0);
    timeline.finish(0, failed: false);
    expect(rail(0), '───────╴');
    ms += 250;
    expect(rail(0, status: 'parked'), '──────╴┄');
    expect(timeline.rate(0, timeline.tick), 1);
    ms += 10000;
    expect(rail(0, status: 'off'), '        ');
  });

  test('a cancelled assignment is not a completion and slots are independent', () {
    timeline.start(0, 'a');
    timeline.start(1, 'b');
    ms = 500;
    timeline.cancel(0);
    expect(rail(0), '       ·');
    expect(rail(1), '     ╺━━');
    timeline.finish(1, failed: false);
    ms = 750;
    expect(timeline.rate(0, timeline.tick), 0);
    expect(timeline.rate(1, timeline.tick), 1);
    expect(rail(1), '    ╶─╴·');
  });
}
