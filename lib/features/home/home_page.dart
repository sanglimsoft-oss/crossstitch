import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';

import '../../core/app_info.dart';
import '../../core/tr.dart';
import '../../data/project.dart';
import '../../data/providers.dart';
import '../import/import_flow.dart';
import '../settings/settings_page.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(projectsProvider);
    final list = projects.value ?? const [];
    final latest = list.firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t(AppInfo.nameEn, AppInfo.nameKo)),
        actions: [
          IconButton(
            tooltip: context.t('Settings', '설정'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
            ),
          ),
        ],
      ),
      bottomNavigationBar: ActionDock(
        action: ActionDot(
          icon: Icons.add,
          tooltip: context.t('Add chart', '도안 추가'),
          onPressed: () => importChart(context, ref),
        ),
        title: latest == null
            ? context.t('Add chart', '도안 추가')
            : context.t('Continue', '이어 하기'),
        caption: latest == null
            ? null
            : '${latest.name} · '
                  '${latest.progress.overall.percent.toStringAsFixed(1)}%',
        onTap: latest == null
            ? () => importChart(context, ref)
            : () => openProject(context, latest.id),
      ),
      body: projects.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Text(
            context.t('Could not read your charts.', '도안을 읽지 못했습니다.'),
          ),
        ),
        data: (list) => list.isEmpty
            ? const _Empty()
            : GridView.builder(
                padding: const EdgeInsets.all(SlGap.m),
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 220,
                  mainAxisExtent:
                      124 + MediaQuery.textScalerOf(context).scale(56),
                  mainAxisSpacing: SlGap.s,
                  crossAxisSpacing: SlGap.s,
                ),
                itemCount: list.length,
                itemBuilder: (context, i) => _ProjectTile(list[i]),
              ),
      ),
    );
  }
}

class _Empty extends ConsumerWidget {
  const _Empty();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(SlGap.l),
      child: Column(
        children: [
          Text(
            context.t(
              'Open a chart you own, line up the grid, and mark the '
                  'stitches you have finished.',
              '가지고 있는 도안을 열고 격자를 맞춘 뒤, 수놓은 칸을 표시하세요.',
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: SlGap.m),
          TextButton(
            onPressed: () => addSample(context, ref),
            child: Text(context.t('Try the sample chart', '예시 도안 열기')),
          ),
        ],
      ),
    ),
  );
}

/// A chart as a tile: its picture, how far it is and the menu.
class _ProjectTile extends ConsumerWidget {
  const _ProjectTile(this.project);

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final tally = project.progress.overall;
    final image = ref.watch(chartImageProvider(project.id)).value;
    const fallback = Center(child: Icon(Icons.grid_on));
    final soft = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Material(
      color: theme.colorScheme.surfaceContainer,
      borderRadius: slCorners,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openProject(context, project.id),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  image == null
                      ? fallback
                      : Image.memory(
                          image,
                          cacheWidth: 440,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => fallback,
                        ),
                  Positioned(
                    top: SlGap.xs,
                    right: SlGap.xs,
                    child: Material(
                      color: theme.colorScheme.surfaceContainer,
                      shape: const CircleBorder(),
                      child: PopupMenuButton<bool>(
                        onSelected: (delete) => delete
                            ? _confirmDelete(context, ref)
                            : _rename(context, ref),
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: false,
                            child: Text(context.t('Rename', '이름 바꾸기')),
                          ),
                          PopupMenuItem(
                            value: true,
                            child: Text(context.t('Delete', '삭제')),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            LinearProgressIndicator(value: tally.percent / 100),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    project.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(
                    '${tally.percent.toStringAsFixed(1)}% · '
                    '${tally.done}/${tally.total}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: soft,
                  ),
                  Text(
                    formatDuration(project.log.totalDuration),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: soft,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _rename(BuildContext context, WidgetRef ref) async {
    var name = project.name;
    final notifier = ref.read(projectsProvider.notifier);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(context.t('Rename', '이름 바꾸기')),
        content: TextFormField(
          initialValue: name,
          autofocus: true,
          maxLength: 60,
          onChanged: (value) => name = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.t('Cancel', '취소')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(context.t('Save', '저장')),
          ),
        ],
      ),
    );
    if (saved == true && name.trim().isNotEmpty) {
      await notifier.edit(project.id, (p) => p.copyWith(name: name.trim()));
    }
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(projectsProvider.notifier);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(context.t('Delete this chart?', '이 도안을 삭제할까요?')),
        content: Text(
          context.t(
            'Progress, threads and work time are deleted too.',
            '진행 표시·실 목록·작업 시간도 함께 지워집니다.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.t('Cancel', '취소')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(context.t('Delete', '삭제')),
          ),
        ],
      ),
    );
    if (yes == true) await notifier.remove(project.id);
  }
}
