import 'package:quinco/src/models/nav_destination.dart';

class NavEntry {
  const NavEntry({required this.destination, this.documentId, this.tagId});

  factory NavEntry.initial() =>
      const NavEntry(destination: NavDestination.documents);

  final NavDestination destination;

  final String? documentId;

  final int? tagId;

  bool sameAs(NavEntry other) =>
      destination == other.destination &&
      documentId == other.documentId &&
      tagId == other.tagId;
}

class NavigationHistory {
  NavigationHistory({
    int maxLength = 50,
    NavEntry? initial,
  })  : _maxLength = maxLength,
        _entries = [initial ?? NavEntry.initial()],
        _index = 0;

  final int _maxLength;

  final List<NavEntry> _entries;

  int _index;

  NavEntry get current => _entries[_index];

  Iterable<NavEntry> get entries => List.unmodifiable(_entries);

  int get index => _index;

  bool get canGoBack => _index > 0;

  bool get canGoForward => _index < _entries.length - 1;

  void push(NavEntry entry) {
    if (_entries[_index].sameAs(entry)) return;
    _entries.removeRange(_index + 1, _entries.length);
    _entries.add(entry);
    _index++;
    while (_entries.length > _maxLength) {
      _entries.removeAt(0);
      _index--;
    }
  }

  void reset(NavEntry entry) {
    _entries
      ..clear()
      ..add(entry);
    _index = 0;
  }

  NavEntry? goBack() => _goTo(_index - 1);

  NavEntry? goForward() => _goTo(_index + 1);

  NavEntry? goTo(int target) => _goTo(target);

  NavEntry? _goTo(int target) {
    if (target < 0 || target >= _entries.length) return null;
    _index = target;
    return _entries[target];
  }
}
