import 'package:crossstitch_core/crossstitch_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';

import '../../core/tr.dart';
import '../../data/providers.dart';

/// Screen colors offered for quick choice; not tied to any thread brand.
const _swatches = [
  0x000000,
  0xFFFFFF,
  0x9E9E9E,
  0xB71C1C,
  0xE57373,
  0xE65100,
  0xF9A825,
  0x827717,
  0x2E7D32,
  0x00695C,
  0x1565C0,
  0x283593,
  0x6A1B9A,
  0xAD1457,
  0x5D4037,
  0xD7B899,
];

Color _color(int rgb) => Color(0xFF000000 | rgb);

class ThreadsPage extends ConsumerStatefulWidget {
  const ThreadsPage({super.key, required this.id});

  final String id;

  @override
  ConsumerState<ThreadsPage> createState() => _ThreadsPageState();
}

class _ThreadsPageState extends ConsumerState<ThreadsPage> {
  var _missingOnly = false;

  void _change(ThreadList Function(ThreadList) change) => ref
      .read(projectsProvider.notifier)
      .edit(widget.id, (p) => p.copyWith(threads: change(p.threads)));

  Future<void> _edit(ThreadList list, [Thread? thread]) async {
    final result = await showDialog<Thread>(
      context: context,
      builder: (_) => _ThreadDialog(list: list, thread: thread),
    );
    if (result == null || !mounted) return;
    _change((current) {
      if (thread == null || thread.number == result.number) {
        return current.put(result);
      }
      // Renumbered: replace in place.
      return ThreadList([
        for (final t in current.threads) t.number == thread.number ? result : t,
      ]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(projectProvider(widget.id))?.threads ?? ThreadList();
    final shown = _missingOnly ? list.missing : list.threads;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Threads', '실 목록'))),
      bottomNavigationBar: ActionDock(
        action: ActionDot(
          icon: Icons.add,
          tooltip: context.t('Add thread', '실 추가'),
          onPressed: () => _edit(list),
        ),
        title: context.t('Add thread', '실 추가'),
        caption: context.t(
          '${list.threads.length} threads',
          '실 ${list.threads.length}개',
        ),
        onTap: () => _edit(list),
      ),
      body: Column(
        children: [
          SwitchListTile(
            title: Text(
              context.t(
                'Only threads to buy (${list.missing.length})',
                '사야 할 실만 보기 (${list.missing.length})',
              ),
            ),
            value: _missingOnly,
            onChanged: (value) => setState(() => _missingOnly = value),
          ),
          Expanded(
            child: shown.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        list.threads.isEmpty
                            ? context.t('No threads yet.', '아직 등록한 실이 없습니다.')
                            : context.t(
                                'You have every thread.',
                                '모든 실을 가지고 있습니다.',
                              ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: SlGap.m),
                    itemCount: shown.length,
                    itemBuilder: (context, i) {
                      final thread = shown[i];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Theme.of(context)
                              .colorScheme
                              .outline,
                          child: CircleAvatar(
                            radius: 18,
                            backgroundColor: _color(thread.color),
                          ),
                        ),
                        title: Text(
                          thread.number,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: thread.name.isEmpty
                            ? null
                            : Text(
                                thread.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                        onTap: () => _edit(list, thread),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Checkbox(
                              semanticLabel: context.t('Owned', '보유'),
                              value: thread.owned,
                              onChanged: (value) => _change(
                                (l) => l.put(thread.copyWith(owned: value)),
                              ),
                            ),
                            IconButton(
                              tooltip: context.t('Delete', '삭제'),
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () =>
                                  _change((l) => l.remove(thread.number)),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ThreadDialog extends StatefulWidget {
  const _ThreadDialog({required this.list, this.thread});

  final ThreadList list;
  final Thread? thread;

  @override
  State<_ThreadDialog> createState() => _ThreadDialogState();
}

class _ThreadDialogState extends State<_ThreadDialog> {
  late final _number = TextEditingController(text: widget.thread?.number);
  late final _name = TextEditingController(text: widget.thread?.name);
  late int _rgb = widget.thread?.color ?? _swatches.first;
  late final _hex = TextEditingController(text: _hexOf(_rgb));
  late bool _owned = widget.thread?.owned ?? false;
  String? _error;

  static String _hexOf(int rgb) =>
      rgb.toRadixString(16).padLeft(6, '0').toUpperCase();

  @override
  void dispose() {
    _number.dispose();
    _name.dispose();
    _hex.dispose();
    super.dispose();
  }

  void _save() {
    final number = _number.text.trim();
    final taken =
        number != widget.thread?.number &&
        widget.list.threads.any((t) => t.number == number);
    if (number.isEmpty || taken) {
      setState(
        () => _error = taken
            ? context.t('Already in the list', '이미 있는 번호입니다')
            : context.t('Enter a number', '번호를 입력하세요'),
      );
      return;
    }
    Navigator.of(context).pop(
      Thread(
        number: number,
        name: _name.text.trim(),
        color: _rgb,
        owned: _owned,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(
      widget.thread == null
          ? context.t('Add thread', '실 추가')
          : context.t('Edit thread', '실 수정'),
    ),
    content: SizedBox(
      width: 320,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('threadNumber'),
            controller: _number,
            autofocus: widget.thread == null,
            decoration: InputDecoration(
              labelText: context.t('Number', '번호'),
              errorText: _error,
            ),
          ),
          TextField(
            controller: _name,
            decoration: InputDecoration(labelText: context.t('Name', '이름')),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final rgb in _swatches)
                Semantics(
                  button: true,
                  selected: rgb == _rgb,
                  label: '#${_hexOf(rgb)}',
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() {
                      _rgb = rgb;
                      _hex.text = _hexOf(rgb);
                    }),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: _color(rgb),
                        shape: BoxShape.circle,
                        border: Border.all(
                          width: rgb == _rgb ? 3 : 1,
                          color: rgb == _rgb
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.outline,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          TextField(
            controller: _hex,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F]')),
              LengthLimitingTextInputFormatter(6),
            ],
            decoration: InputDecoration(
              labelText: context.t('Color code', '색 코드'),
              prefixText: '#',
            ),
            onChanged: (value) {
              if (value.length == 6) {
                setState(() => _rgb = int.parse(value, radix: 16));
              }
            },
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.t('I have it', '가지고 있음')),
            value: _owned,
            onChanged: (value) => setState(() => _owned = value ?? false),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.t('Cancel', '취소')),
      ),
      FilledButton(onPressed: _save, child: Text(context.t('Save', '저장'))),
    ],
  );
}
