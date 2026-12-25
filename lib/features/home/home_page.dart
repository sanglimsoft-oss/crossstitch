import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
      floatingActionButton: projects.value?.isNotEmpty ?? false
          ? FloatingActionButton.extended(
              onPressed: () => importChart(context, ref),
              icon: const Icon(Icons.add),
              label: Text(context.t('Add chart', '도안 추가')),
            )
          : null,
      body: projects.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Text(
            context.t('Could not read your charts.', '도안을 읽지 못했습니다.'),
          ),
        ),
        data: (list) => list.isEmpty
            ? const _Empty()
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                itemCount: list.length,
                itemBuilder: (context, i) => _ProjectCard(list[i]),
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
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(
            Icons.grid_on,
            size: 64,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 16),
          Text(
            context.t(
              'Open a chart you own, line up the grid, and mark the '
                  'stitches you have finished.',
              '가지고 있는 도안을 열고 격자를 맞춘 뒤, 수놓은 칸을 표시하세요.',
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => importChart(context, ref),
            icon: const Icon(Icons.add),
            label: Text(context.t('Add chart', '도안 추가')),
          ),
          TextButton(
            onPressed: () => addSample(context, ref),
            child: Text(context.t('Try the sample chart', '예시 도안 열기')),
          ),
        ],
      ),
    ),
  );
}

class _ProjectCard extends ConsumerWidget {
  const _ProjectCard(this.project);

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tally = project.progress.overall;
    final image = ref.watch(chartImageProvider(project.id)).value;
    const fallback = Icon(Icons.grid_on);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openProject(context, project.id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 64,
                child: image == null
                    ? fallback
                    : Image.memory(
                        image,
                        cacheWidth: 192,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => fallback,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      project.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(value: tally.percent / 100),
                    const SizedBox(height: 4),
                    Text(
                      '${tally.percent.toStringAsFixed(1)}% · '
                      '${tally.done}/${tally.total} · '
                      '${formatDuration(project.log.totalDuration)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              PopupMenuButton<bool>(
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
            ],
          ),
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
