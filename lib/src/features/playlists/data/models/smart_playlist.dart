import 'package:meloplay/src/core/media/media_library.dart';

enum SmartRuleMatchMode { all, any }

enum SmartRuleField {
  title,
  artist,
  album,
  genre,
  folder,
  isFavorite,
  playCount,
  durationMs,
  dateAddedDays,
}

enum SmartRuleOperator {
  contains,
  equals,
  greaterThan,
  lessThan,
  isTrue,
  isFalse,
  withinDays,
}

enum SmartSortBy { title, artist, playCountDesc, durationDesc, dateAddedDesc }

class SmartPlaylistRule {
  const SmartPlaylistRule({
    required this.field,
    required this.operator,
    this.value = '',
  });

  final SmartRuleField field;
  final SmartRuleOperator operator;
  final String value;

  Map<String, dynamic> toJson() => {
    'field': field.name,
    'operator': operator.name,
    'value': value,
  };

  static SmartPlaylistRule? tryFromJson(Map<dynamic, dynamic> raw) {
    final rawField = raw['field']?.toString();
    final rawOp = raw['operator']?.toString();
    if (rawField == null || rawOp == null) return null;

    SmartRuleField? field;
    for (final f in SmartRuleField.values) {
      if (f.name == rawField) {
        field = f;
        break;
      }
    }
    SmartRuleOperator? op;
    for (final o in SmartRuleOperator.values) {
      if (o.name == rawOp) {
        op = o;
        break;
      }
    }
    if (field == null || op == null) return null;
    final val = (raw['value']?.toString() ?? '').trim();
    if (val.length > 256) return null;
    return SmartPlaylistRule(field: field, operator: op, value: val);
  }
}

class SmartPlaylistDefinition {
  const SmartPlaylistDefinition({
    this.matchMode = SmartRuleMatchMode.all,
    this.rules = const [],
    this.sortBy = SmartSortBy.title,
    this.limit,
    this.isValid = true,
  });

  static const int maxRules = 12;

  final SmartRuleMatchMode matchMode;
  final List<SmartPlaylistRule> rules;
  final SmartSortBy sortBy;
  final int? limit;
  final bool isValid;

  Map<String, dynamic> toJson() => {
    'version': 1,
    'matchMode': matchMode.name,
    'rules': rules.take(maxRules).map((r) => r.toJson()).toList(),
    'sortBy': sortBy.name,
    if (limit != null) 'limit': limit,
  };

  factory SmartPlaylistDefinition.fromJson(Map<dynamic, dynamic> raw) {
    final version = (raw['version'] as num?)?.toInt() ?? 1;
    if (version != 1) {
      return const SmartPlaylistDefinition(isValid: false);
    }

    final rawMode = raw['matchMode']?.toString() ?? 'all';
    final matchMode = rawMode == 'any'
        ? SmartRuleMatchMode.any
        : SmartRuleMatchMode.all;

    final rawSort = raw['sortBy']?.toString() ?? 'title';
    var sortBy = SmartSortBy.title;
    for (final s in SmartSortBy.values) {
      if (s.name == rawSort) {
        sortBy = s;
        break;
      }
    }

    final rawRules = raw['rules'];
    if (rawRules is! List || rawRules.isEmpty || rawRules.length > maxRules) {
      return const SmartPlaylistDefinition(isValid: false);
    }

    final rules = <SmartPlaylistRule>[];
    for (final item in rawRules) {
      if (item is! Map) {
        return const SmartPlaylistDefinition(isValid: false);
      }
      final parsed = SmartPlaylistRule.tryFromJson(item);
      if (parsed == null) {
        // Unknown future rule type fails closed so it never matches all tracks.
        return const SmartPlaylistDefinition(isValid: false);
      }
      rules.add(parsed);
    }

    final rawLimit = (raw['limit'] as num?)?.toInt();
    final limit = (rawLimit != null && rawLimit > 0)
        ? rawLimit.clamp(1, 1000)
        : null;

    return SmartPlaylistDefinition(
      matchMode: matchMode,
      rules: rules,
      sortBy: sortBy,
      limit: limit,
      isValid: true,
    );
  }
}

/// Deterministic, pure-Dart evaluator for [SmartPlaylistDefinition].
class SmartPlaylistEvaluator {
  const SmartPlaylistEvaluator._();

  static List<SongModel> evaluate(
    SmartPlaylistDefinition definition,
    List<SongModel> librarySongs, {
    required Set<String> favoriteIds,
    required Map<String, int> playCounts,
    DateTime? now,
  }) {
    if (!definition.isValid || definition.rules.isEmpty) {
      return const [];
    }

    final refNow = now ?? DateTime.now();
    final matched = <SongModel>[];
    for (final song in librarySongs) {
      final matches = definition.matchMode == SmartRuleMatchMode.all
          ? definition.rules.every(
              (r) => _matchesRule(
                r,
                song,
                favoriteIds: favoriteIds,
                playCounts: playCounts,
                now: refNow,
              ),
            )
          : definition.rules.any(
              (r) => _matchesRule(
                r,
                song,
                favoriteIds: favoriteIds,
                playCounts: playCounts,
                now: refNow,
              ),
            );
      if (matches) {
        matched.add(song);
      }
    }

    matched.sort((a, b) {
      final cmp = switch (definition.sortBy) {
        SmartSortBy.title => a.title.toLowerCase().compareTo(
          b.title.toLowerCase(),
        ),
        SmartSortBy.artist => (a.artist ?? '').toLowerCase().compareTo(
          (b.artist ?? '').toLowerCase(),
        ),
        SmartSortBy.playCountDesc =>
          (playCounts[b.id.toString()] ?? 0).compareTo(
            playCounts[a.id.toString()] ?? 0,
          ),
        SmartSortBy.durationDesc => (b.duration ?? 0).compareTo(
          a.duration ?? 0,
        ),
        SmartSortBy.dateAddedDesc => (b.dateAdded ?? 0).compareTo(
          a.dateAdded ?? 0,
        ),
      };
      return cmp != 0 ? cmp : a.id.compareTo(b.id);
    });

    final limit = definition.limit;
    if (limit != null && matched.length > limit) {
      return matched.sublist(0, limit);
    }
    return matched;
  }

  static bool _matchesRule(
    SmartPlaylistRule rule,
    SongModel song, {
    required Set<String> favoriteIds,
    required Map<String, int> playCounts,
    required DateTime now,
  }) {
    final needle = rule.value.trim().toLowerCase();
    switch (rule.field) {
      case SmartRuleField.title:
        return _matchText(song.title, needle, rule.operator);
      case SmartRuleField.artist:
        return _matchText(song.artist ?? '', needle, rule.operator);
      case SmartRuleField.album:
        return _matchText(song.album ?? '', needle, rule.operator);
      case SmartRuleField.genre:
        return _matchText(song.genre ?? '', needle, rule.operator);
      case SmartRuleField.folder:
        return _matchText(song.data, needle, rule.operator);
      case SmartRuleField.isFavorite:
        final fav = favoriteIds.contains(song.id.toString());
        return rule.operator == SmartRuleOperator.isFalse ? !fav : fav;
      case SmartRuleField.playCount:
        final target = int.tryParse(needle);
        if (target == null) return false;
        final count = playCounts[song.id.toString()] ?? 0;
        return _matchNumber(count, target, rule.operator);
      case SmartRuleField.durationMs:
        final target = int.tryParse(needle);
        if (target == null) return false;
        final dur = song.duration ?? 0;
        return _matchNumber(dur, target, rule.operator);
      case SmartRuleField.dateAddedDays:
        final days = int.tryParse(needle);
        if (days == null || days < 0) return false;
        final addedSec = song.dateAdded ?? 0;
        if (addedSec <= 0) return false;
        final addedDt = DateTime.fromMillisecondsSinceEpoch(addedSec * 1000);
        final cutoff = now.subtract(Duration(days: days));
        return !addedDt.isBefore(cutoff);
    }
  }

  static bool _matchText(String haystack, String needle, SmartRuleOperator op) {
    if (needle.isEmpty) return false;
    final norm = haystack.trim().toLowerCase();
    return switch (op) {
      SmartRuleOperator.equals => norm == needle,
      SmartRuleOperator.contains => norm.contains(needle),
      _ => false,
    };
  }

  static bool _matchNumber(int actual, int target, SmartRuleOperator op) {
    return switch (op) {
      SmartRuleOperator.equals => actual == target,
      SmartRuleOperator.greaterThan => actual > target,
      SmartRuleOperator.lessThan => actual < target,
      _ => false,
    };
  }
}
