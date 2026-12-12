import 'package:is_logbook_client/is_logbook_client.dart' show Entry;
import 'package:is_shapes/is_shapes.dart' show TrajectoryId;

/// Sorts the logbook's entries by trajectory, so each loop is handed its own
/// and no other's: each admission that started it or was placed on it, its
/// root, and the entries the logbook stamps with it, the airlock's decisions
/// and outcomes on its proposals among them. A relayed event, the bytes a
/// stranger sent, is handed to no loop: its admission carries what was made
/// of it.
final class TrajectoryRouter {
  final _history = <TrajectoryId, List<Entry>>{};

  /// [admitted] started [trajectory].
  void started(TrajectoryId trajectory, Entry admitted) {
    _history.putIfAbsent(trajectory, () => []).add(admitted);
  }

  /// [trajectory]'s chain starts at [root], its users-assigned entry.
  void rooted(TrajectoryId trajectory, Entry root) {
    _history.putIfAbsent(trajectory, () => []).add(root);
  }

  /// [admitted] was placed on [trajectory]; false if it isn't live.
  bool placed(TrajectoryId trajectory, Entry admitted) {
    final history = _history[trajectory];
    if (history == null) return false;
    history.add(admitted);
    return true;
  }

  /// The trajectory [entry] is stamped with, kept in its history; null if
  /// none is live.
  TrajectoryId? route(Entry entry) {
    final trajectory = entry.trajectory;
    if (trajectory == null) return null;
    final history = _history[trajectory];
    if (history == null) return null;
    history.add(entry);
    return trajectory;
  }

  List<Entry> history(TrajectoryId trajectory) =>
      List.unmodifiable(_history[trajectory] ?? const []);

  void ended(TrajectoryId trajectory) {
    _history.remove(trajectory);
  }
}
