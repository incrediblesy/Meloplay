import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/home/bloc/home_dashboard/home_dashboard_cubit.dart';
import 'package:meloplay/src/features/home/bloc/home_dashboard/home_dashboard_state.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';

void main() {
  group('HomeDashboardCubit', () {
    test(
      'updates activity period even when optional data sources are absent',
      () async {
        final cubit = HomeDashboardCubit();
        addTearDown(cubit.close);

        await cubit.setActivityPeriod(ListeningStatsPeriod.month);

        expect(cubit.state.activityPeriod, ListeningStatsPeriod.month);
        expect(cubit.state.activitySummary.period, ListeningStatsPeriod.month);
        expect(cubit.state.sectionOrder, defaultHomeSectionOrder);
      },
    );

    test('ignores a no-op activity period selection', () async {
      final cubit = HomeDashboardCubit();
      addTearDown(cubit.close);
      final initialState = cubit.state;

      await cubit.setActivityPeriod(ListeningStatsPeriod.week);

      expect(identical(cubit.state, initialState), isTrue);
    });
  });
}
