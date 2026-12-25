import 'package:crossstitch_core/crossstitch_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/tr.dart';
import '../../data/providers.dart';
import 'block_map.dart';

/// Shows the numbers of a project. Completes with a stitch to go to when a
/// section of the map was tapped.
Future<CellPos?> showStats(BuildContext context, String id) =>
    showModalBottomSheet<CellPos>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _Stats(id),
    );

class _Stats extends ConsumerWidget {
  const _Stats(this.id);

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final project = ref.watch(projectProvider(id));
    if (project == null) return const SizedBox.shrink();
    final tally = project.progress.overall;
    final log = project.log;
    final pace = log.stitchesPerHour;
    final row = project.progress.currentRow;
    final estimate = log.estimate(tally.remaining, DateTime.now());
    final dates = MaterialLocalizations.of(context);
    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 12),
          Flexible(child: Text(value, textAlign: TextAlign.end)),
        ],
      ),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          line(
            context.t('Finished stitches', '완료한 칸'),
            '${tally.done}/${tally.total}',
          ),
          line(
            context.t('Progress', '진행률'),
            '${tally.percent.toStringAsFixed(1)}%',
          ),
          line(context.t('Remaining', '남은 칸'), '${tally.remaining}'),
          if (row != null)
            line(
              context.t('Row ${row + 1}', '${row + 1}행'),
              '${project.progress.rowTally(row)}',
            ),
          line(
            context.t('Work time', '작업 시간'),
            formatDuration(log.totalDuration),
          ),
          if (pace != null)
            line(
              context.t('Stitches per hour', '시간당 칸'),
              pace.toStringAsFixed(0),
            ),
          if (estimate != null && !tally.isComplete)
            line(
              context.t('Finish at this pace', '이 속도라면 완성'),
              dates.formatMediumDate(estimate.date),
            ),
          const Divider(height: 24),
          Text(
            context.t('Sections', '구역별 진행'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Text(
              context.t(
                'Each square is 10 by 10 stitches. Tap one to go there.',
                '한 칸은 10×10 구역입니다. 누르면 그곳으로 이동합니다.',
              ),
            ),
          ),
          BlockMap(
            progress: project.progress,
            onPick: (cell) => Navigator.of(context).pop(cell),
          ),
          const Divider(height: 24),
          Text(
            context.t('Work log', '작업 기록'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (log.sessions.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                context.t(
                  'Sessions appear after you mark stitches or work for a '
                      'minute.',
                  '칸을 표시하거나 1분 이상 작업하면 기록이 남습니다.',
                ),
              ),
            ),
          for (final WorkSession s in log.sessions.reversed)
            line(
              dates.formatMediumDate(s.start),
              '${formatDuration(s.duration)} · '
              '${context.t('${s.stitches} stitches', '${s.stitches}칸')}',
            ),
        ],
      ),
    );
  }
}
