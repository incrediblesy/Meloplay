import 'package:meloplay/src/shared/media/library/media_library.dart';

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

  static const int maxValueLength = 256;
  static const int maxPlayCountValue = 1000000;
  static const int maxDurationMsValue = 86400000; // 24 hours
  static const int maxDateAddedDaysValue = 36500; // ~100 years

  /// Returns the exact set of valid operators for [field].
  static Set<SmartRuleOperator> allowedOperatorsFor(SmartRuleField field) {
    return switch (field) {
      SmartRuleField.title ||
      SmartRuleField.artist ||
      SmartRuleField.album ||
      SmartRuleField.genre ||
      SmartRuleField.folder => const {
        SmartRuleOperator.contains,
        SmartRuleOperator.equals,
      },
      SmartRuleField.isFavorite => const {
        SmartRuleOperator.isTrue,
        SmartRuleOperator.isFalse,
      },
      SmartRuleField.playCount || SmartRuleField.durationMs => const {
        SmartRuleOperator.equals,
        SmartRuleOperator.greaterThan,
        SmartRuleOperator.lessThan,
      },
      SmartRuleField.dateAddedDays => const {SmartRuleOperator.withinDays},
    };
  }

  /// Validates field/operator compatibility and value format/range.
  bool get isValidRule {
    if (!allowedOperatorsFor(field).contains(operator)) return false;
    final trimmed = value.trim();
    if (trimmed.length > maxValueLength) return false;
    switch (field) {
      case SmartRuleField.title:
      case SmartRuleField.artist:
      case SmartRuleField.album:
      case SmartRuleField.genre:
      case SmartRuleField.folder:
        return trimmed.isNotEmpty;
      case SmartRuleField.isFavorite:
        return true;
      case SmartRuleField.playCount:
        final n = int.tryParse(trimmed);
        return n != null && n >= 0 && n <= maxPlayCountValue;
      case SmartRuleField.durationMs:
        final n = int.tryParse(trimmed);
        return n != null && n >= 0 && n <= maxDurationMsValue;
      case SmartRuleField.dateAddedDays:
        final n = int.tryParse(trimmed);
        return n != null && n >= 0 && n <= maxDateAddedDaysValue;
    }
  }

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
    if (val.length > maxValueLength) return null;
    final rule = SmartPlaylistRule(field: field, operator: op, value: val);
    return rule.isValidRule ? rule : null;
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
  static const int maxLimit = 1000;

  final SmartRuleMatchMode matchMode;
  final List<SmartPlaylistRule> rules;
  final SmartSortBy sortBy;
  final int? limit;
  final bool isValid;

  /// Full structural & semantic validation (usable before save, evaluation,
  /// and backup import).
  bool get isValidDefinition {
    if (!isValid) return false;
    if (rules.isEmpty || rules.length > maxRules) return false;
    if (limit != null && (limit! < 1 || limit! > maxLimit)) return false;
    return rules.every((r) => r.isValidRule);
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'matchMode': matchMode.name,
    'rules': rules.take(maxRules).map((r) => r.toJson()).toList(),
    'sortBy': sortBy.name,
    if (limit != null) 'limit': limit,
  };

  factory SmartPlaylistDefinition.fromJson(Map<dynamic, dynamic> raw) {
    final rawVersion = raw['version'];
    if (rawVersion != null && rawVersion is! num) {
      return const SmartPlaylistDefinition(isValid: false);
    }
    final version = (rawVersion as num?)?.toInt() ?? 1;
    if (version != 1) {
      return const SmartPlaylistDefinition(isValid: false);
    }

    final rawMode = raw['matchMode'];
    final SmartRuleMatchMode matchMode;
    if (rawMode == null || rawMode == 'all') {
      matchMode = SmartRuleMatchMode.all;
    } else if (rawMode == 'any') {
      matchMode = SmartRuleMatchMode.any;
    } else {
      return const SmartPlaylistDefinition(isValid: false);
    }

    final rawSort = raw['sortBy'];
    SmartSortBy? sortBy;
    if (rawSort == null) {
      sortBy = SmartSortBy.title;
    } else {
      final sortStr = rawSort.toString();
      for (final s in SmartSortBy.values) {
        if (s.name == sortStr) {
          sortBy = s;
          break;
        }
      }
    }
    if (sortBy == null) {
      return const SmartPlaylistDefinition(isValid: false);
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
        return const SmartPlaylistDefinition(isValid: false);
      }
      rules.add(parsed);
    }

    final rawLimit = raw['limit'];
    int? limit;
    if (rawLimit != null) {
      if (rawLimit is! num || rawLimit != rawLimit.truncate()) {
        return const SmartPlaylistDefinition(isValid: false);
      }
      final intLimit = rawLimit.toInt();
      if (intLimit < 1 || intLimit > maxLimit) {
        return const SmartPlaylistDefinition(isValid: false);
      }
      limit = intLimit;
    }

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
    if (!definition.isValidDefinition) {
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
