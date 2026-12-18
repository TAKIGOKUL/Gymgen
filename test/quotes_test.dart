import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/services/quotes.dart';

void main() {
  const a = Quote(1, 'Alpha line here', 'A', moments: {Moment.gymDay});
  const b = Quote(2, 'Beta line here', 'B', moments: {Moment.gymDay});
  const c = Quote(3, 'Gamma line here', 'C', moments: {Moment.comeback});

  test('picks by moment and does not repeat until all are used', () {
    Quotes.use([a, b, c]);
    final first = Quotes.pick(Moment.gymDay), second = Quotes.pick(Moment.gymDay);
    expect({first.id, second.id}, {1, 2});
    expect(Quotes.pick(Moment.comeback).id, 3);
  });

  test('unknown moment falls back to any quote; quote of the day is stable', () {
    Quotes.use([a, b, c]);
    expect([1, 2, 3], contains(Quotes.pick('nope').id));
    final d = DateTime(2026, 12, 18);
    expect(Quotes.ofTheDay(Moment.gymDay, d).id, Quotes.ofTheDay(Moment.gymDay, d).id);
  });

  test('reads the API shape', () {
    final q = Quote.fromJson({'id': 7, 'text': 'x y z', 'author': 'Yoda', 'kind': 'character', 'moments': ['gym_day'], 'tags': ['belief']});
    expect(q.line, '“x y z” — Yoda');
    expect(q.moments, {'gym_day'});
  });
}
