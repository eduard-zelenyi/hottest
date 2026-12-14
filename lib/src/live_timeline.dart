import 'dart:math';

/// Each slot retains ten seconds, independent of how many tests it executes.
/// A new run (including each watch rerun) starts with an empty timeline.
class LiveTimeline {
  LiveTimeline({int Function()? now}) : _now = now ?? _clock();

  static int Function() _clock() {
    final clock = Stopwatch()..start();
    return () => clock.elapsedMilliseconds;
  }

  final int Function() _now;
  final _lanes = <int, _Lane>{};
  static const cellsPerSecond = 4;
  static const seconds = 10;
  static const capacity = seconds * cellsPerSecond;
  static const cellMs = 1000 ~/ cellsPerSecond;

  int get tick => _now() ~/ cellMs;
  _Lane _lane(int slot) => _lanes.putIfAbsent(slot, _Lane.new);

  void start(int slot, String file) {
    _lane(slot).running = (start: tick, file: file);
  }

  void cancel(int slot) => _lane(slot).running = null;

  void finish(int slot, {required bool failed}) {
    final lane = _lane(slot);
    final test = lane.running!;
    lane.running = null;
    final end = tick;
    for (var i = max(test.start, end - capacity + 1); i <= end; i++) {
      final cell = lane.at(i);
      // When consecutive tests share a boundary cell, preserve the
      // previous end cap and file until the new test actually finishes.
      if (i < end && cell.count > 0) continue;
      cell.file = test.file;
      cell.glyph = i == test.start
          ? '╶'
          : i == end
          ? '╴'
          : '─';
      if (i == end) {
        cell.count++;
        cell.failed |= failed;
      }
    }
  }

  /// Count only complete intervals. The partial current cell would make the
  /// displayed rate dip four times a second even under a constant load.
  int rate(int slot, int now) {
    final lane = _lane(slot);
    var count = 0;
    for (var i = max(0, now - cellsPerSecond); i < now; i++) {
      count += lane.at(i).count;
    }
    return count;
  }

  static const _colors = [36, 35, 32, 33, 94, 96, 95, 92];
  String color(String file) => '\x1B[${_colors[file.hashCode % _colors.length]}m';

  String render(int slot, int now, int width, String status) {
    final lane = _lane(slot);
    final running = lane.running;
    final buffer = StringBuffer();
    var previous = '';
    for (var i = now - width + 1; i <= now; i++) {
      if (i < 0) {
        buffer.write(' ');
        continue;
      }
      final cell = lane.at(i);
      final active = running != null && i >= running.start;
      if (i == now && !active && cell.file == null) {
        cell.glyph = switch (status) {
          'parked' => '┄',
          'idle' => '·',
          _ => ' ',
        };
      }
      final file = active && cell.count == 0 ? running.file : cell.file;
      final paint = cell.failed
          ? '\x1B[31m'
          : file == null
          ? '\x1B[2m'
          : color(file);
      if (paint != previous) {
        buffer.write('\x1B[0m$paint');
        previous = paint;
      }
      // Never let another completion or a newly started test hide a failure.
      if (cell.failed) {
        buffer.write('×');
      } else if (cell.count > 1) {
        buffer.write((i + 1) % cellsPerSecond == 0 ? '┴' : '─');
      } else if (active && cell.count == 0) {
        buffer.write(i == running.start ? '╺' : '━');
      } else {
        buffer.write(cell.glyph);
      }
    }
    return '$buffer\x1B[0m';
  }
}

class _Lane {
  final cells = List<_Cell?>.filled(LiveTimeline.capacity, null);
  ({int start, String file})? running;

  _Cell at(int tick) {
    final index = tick % cells.length;
    final cell = cells[index];
    if (cell != null && cell.tick == tick) return cell;
    return cells[index] = _Cell(tick);
  }
}

class _Cell {
  _Cell(this.tick);
  final int tick;
  String? file;
  String glyph = ' ';
  int count = 0;
  bool failed = false;
}
