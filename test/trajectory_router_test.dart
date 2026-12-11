// Each loop is handed its own trajectory's entries and no other's: those the
// logbook stamps with it.
import 'dart:convert';
import 'dart:typed_data';

import 'package:is_content_id/is_content_id.dart' show ObjectId;
import 'package:is_logbook_client/is_logbook_client.dart' show Entry;
import 'package:is_logbook_format/is_logbook_format.dart' show Kind;
import 'package:is_trajectory_runner/is_trajectory_runner.dart';
import 'package:is_shapes/is_shapes.dart' show TrajectoryId;
import 'package:is_trajectory_runner_api/is_trajectory_runner_api.dart'
    show UsersAssignedToTrajectory;
import 'package:test/test.dart';

void main() {
  final turn = Kind.parse('turn')!;
  final replyChunk = Kind.parse('reply-chunk')!;

  Entry frame(Kind kind, ObjectId? previous, String body, {TrajectoryId? on}) {
    final recorded = Uint8List.fromList(
      utf8.encode('${kind.name}\n${previous?.hex ?? '-'}\n$body'),
    );
    return Entry(
      id: ObjectId.of(recorded),
      kind: kind,
      previous: previous,
      trajectory: on,
      recorded: recorded,
    );
  }

  late TrajectoryRouter router;
  final a = TrajectoryId.parse('a1' * 32)!;
  final b = TrajectoryId.parse('b2' * 32)!;
  late Entry rootA, rootB;

  setUp(() {
    router = TrajectoryRouter();
    rootA = frame(UsersAssignedToTrajectory.kind, null, 'a', on: a);
    rootB = frame(UsersAssignedToTrajectory.kind, null, 'b', on: b);
    router
      ..rooted(a, rootA)
      ..rooted(b, rootB);
  });

  test("an entry goes to the trajectory the logbook stamps it with, and no "
      "other's", () {
    final a1 = frame(turn, rootA.id, 'a1', on: a);
    final b1 = frame(turn, rootB.id, 'b1', on: b);
    final a2 = frame(turn, a1.id, 'a2', on: a);
    expect([a1, b1, a2].map(router.route), [a, b, a]);
    expect(router.history(a), [rootA, a1, a2]);
    expect(router.history(b), [rootB, b1]);
  });

  test('the root of an attaching chain goes to the trajectory it is '
      'stamped with, though no previous link reaches it', () {
    final chunk = frame(replyChunk, null, 'chunk', on: a);
    expect(router.route(chunk), a);
    expect(router.history(a), [rootA, chunk]);
  });

  test('the stamp decides, not the previous link', () {
    final unstamped = frame(turn, rootA.id, 'linked to a, stamped nothing');
    expect(router.route(unstamped), isNull);
    expect(router.history(a), [rootA]);
  });

  test("the airlock's decision and outcome on a proposal go to the "
      "trajectory they are stamped with, though they hang off its chain", () {
    final proposal = frame(turn, rootA.id, 'propose', on: a);
    final decided = frame(turn, null, 'decision on the proposal', on: a);
    final outcome = frame(turn, decided.id, 'outcome', on: a);
    expect([proposal, decided, outcome].map(router.route), [a, a, a]);
    expect(router.history(a), [rootA, proposal, decided, outcome]);
    expect(router.route(frame(turn, decided.id, 'unstamped')), isNull);
  });

  test('an admission goes to the trajectory it started or was placed on, '
      'and no other', () {
    final c = TrajectoryId.parse('c3' * 32)!;
    final admission = frame(turn, null, 'admitted');
    router.started(c, admission);
    expect(router.history(c), [admission]);

    final placedB = frame(turn, null, 'placed on b');
    expect(router.placed(b, placedB), isTrue);
    expect(router.history(b), [rootB, placedB]);
    expect(router.history(a), [rootA]);
  });

  test('a relayed event goes to no trajectory', () {
    final raw = frame(Kind.parse('teams-event')!, null, 'teams message');
    expect(router.route(raw), isNull);
    router.started(TrajectoryId.parse('c3' * 32)!, frame(turn, null, 'x'));
    expect(router.history(a), [rootA]);
    expect(router.history(b), [rootB]);
  });

  test('an ended trajectory is handed nothing more', () {
    final a1 = frame(turn, rootA.id, 'a1', on: a);
    router.route(a1);
    router.ended(a);
    expect(router.route(frame(turn, a1.id, 'late', on: a)), isNull);
    expect(router.history(a), isEmpty);
  });
}
