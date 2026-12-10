import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/features/playlists/data/models/smart_playlist.dart';

void main() {
  group('SmartPlaylistEvaluator (P02)', () {
    final songs = [
      SongModel({
        '_id': 1,
        'title': 'Midnight City',
        'artist': 'M83',
        'album': 'Hurry Up',
        'genre': 'Electronic',
        'duration': 243000,
        'date_added': 1700000000,
        '_data': '/music/synth/midnight.mp3',
      }),
      SongModel({
        '_id': 2,
        'title': 'Instant Crush',
        'artist': 'Daft Punk',
        'album': 'RAM',
        'genre': 'Electronic',
        'duration': 337000,
        'date_added': 1700000100,
        '_data': '/music/daft/crush.mp3',
      }),
      SongModel({
        '_id': 3,
        'title': 'Short Interlude',
        'artist': 'Daft Punk',
        'album': 'RAM',
        'genre': 'Ambient',
        'duration': 45000,
        'date_added': 1600000000,
        '_data': '/music/daft/interlude.mp3',
      }),
    ];

    test('evaluates AND (all) rules, sorting, and limit deterministically', () {
      const def = SmartPlaylistDefinition(
        matchMode: SmartRuleMatchMode.all,
        rules: [
          SmartPlaylistRule(
            field: SmartRuleField.genre,
            operator: SmartRuleOperator.equals,
            value: 'electronic',
          ),
          SmartPlaylistRule(
            field: SmartRuleField.playCount,
            operator: SmartRuleOperator.greaterThan,
            value: '2',
          ),
        ],
        sortBy: SmartSortBy.playCountDesc,
        limit: 5,
      );

      final result = SmartPlaylistEvaluator.evaluate(
        def,
        songs,
        favoriteIds: {'1'},
        playCounts: {'1': 5, '2': 10, '3': 20},
      );

      expect(result.map((s) => s.id).toList(), [2, 1]);
    });

    test('evaluates OR (any) rules including favorite and duration', () {
      const def = SmartPlaylistDefinition(
        matchMode: SmartRuleMatchMode.any,
        rules: [
          SmartPlaylistRule(
            field: SmartRuleField.isFavorite,
            operator: SmartRuleOperator.isTrue,
          ),
          SmartPlaylistRule(
            field: SmartRuleField.durationMs,
            operator: SmartRuleOperator.lessThan,
            value: '60000',
          ),
        ],
        sortBy: SmartSortBy.title,
      );

      final result = SmartPlaylistEvaluator.evaluate(
        def,
        songs,
        favoriteIds: {'1'},
        playCounts: const {},
      );

      expect(result.map((s) => s.id).toList(), [1, 3]);
    });

    test(
      'unknown future rule fails closed and never matches entire library',
      () {
        final parsed = SmartPlaylistDefinition.fromJson({
          'version': 1,
          'matchMode': 'all',
          'rules': [
            {'field': 'futureUnknownField', 'operator': 'equals', 'value': 'x'},
          ],
        });

        expect(parsed.isValid, isFalse);
        final result = SmartPlaylistEvaluator.evaluate(
          parsed,
          songs,
          favoriteIds: {'1', '2', '3'},
          playCounts: {'1': 10},
        );
        expect(result, isEmpty);
      },
    );

    test('rejects incompatible field/operator combinations, out-of-range numbers, and unsupported schemas', () {
      // Incompatible field/operator pairs.
      expect(
        const SmartPlaylistRule(
          field: SmartRuleField.title,
          operator: SmartRuleOperator.greaterThan,
          value: 'abc',
        ).isValidRule,
        isFalse,
      );
      expect(
        const SmartPlaylistRule(
          field: SmartRuleField.isFavorite,
          operator: SmartRuleOperator.contains,
          value: 'true',
        ).isValidRule,
        isFalse,
      );
      expect(
        const SmartPlaylistRule(
          field: SmartRuleField.playCount,
          operator: SmartRuleOperator.withinDays,
          value: '5',
        ).isValidRule,
        isFalse,
      );
      expect(
        const SmartPlaylistRule(
          field: SmartRuleField.dateAddedDays,
          operator: SmartRuleOperator.equals,
          value: '7',
        ).isValidRule,
        isFalse,
      );

      // Numeric range & empty value checks.
      expect(
        const SmartPlaylistRule(
          field: SmartRuleField.artist,
          operator: SmartRuleOperator.contains,
          value: '   ',
        ).isValidRule,
        isFalse,
      );
      expect(
        const SmartPlaylistRule(
          field: SmartRuleField.playCount,
          operator: SmartRuleOperator.greaterThan,
          value: '-1',
        ).isValidRule,
        isFalse,
      );
      expect(
        const SmartPlaylistRule(
          field: SmartRuleField.durationMs,
          operator: SmartRuleOperator.lessThan,
          value: '999999999',
        ).isValidRule,
        isFalse,
      );
      expect(
        const SmartPlaylistRule(
          field: SmartRuleField.dateAddedDays,
          operator: SmartRuleOperator.withinDays,
          value: '50000',
        ).isValidRule,
        isFalse,
      );

      // Schema checks: unsupported version, unknown matchMode/sortBy, bad limit.
      expect(
        SmartPlaylistDefinition.fromJson({
          'version': 2,
          'matchMode': 'all',
          'rules': [
            {'field': 'isFavorite', 'operator': 'isTrue', 'value': ''},
          ],
        }).isValidDefinition,
        isFalse,
      );
      expect(
        SmartPlaylistDefinition.fromJson({
          'version': 1,
          'matchMode': 'xor',
          'rules': [
            {'field': 'isFavorite', 'operator': 'isTrue', 'value': ''},
          ],
        }).isValidDefinition,
        isFalse,
      );
      expect(
        SmartPlaylistDefinition.fromJson({
          'version': 1,
          'matchMode': 'all',
          'sortBy': 'randomFutureSort',
          'rules': [
            {'field': 'isFavorite', 'operator': 'isTrue', 'value': ''},
          ],
        }).isValidDefinition,
        isFalse,
      );
      expect(
        SmartPlaylistDefinition.fromJson({
          'version': 1,
          'matchMode': 'all',
          'limit': 5000,
          'rules': [
            {'field': 'isFavorite', 'operator': 'isTrue', 'value': ''},
          ],
        }).isValidDefinition,
        isFalse,
      );

      // Evaluator fails closed even on directly constructed invalid definitions.
      const badDef = SmartPlaylistDefinition(
        matchMode: SmartRuleMatchMode.all,
        rules: [
          SmartPlaylistRule(
            field: SmartRuleField.title,
            operator: SmartRuleOperator.greaterThan,
            value: 'a',
          ),
        ],
      );
      expect(badDef.isValidDefinition, isFalse);
      expect(
        SmartPlaylistEvaluator.evaluate(
          badDef,
          songs,
          favoriteIds: {'1'},
          playCounts: {'1': 10},
        ),
        isEmpty,
      );
    });
  });
}
