import 'dart:io';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/guild_state.dart';
import '../models/rest_break.dart';
import '../services/backup.dart';
import '../services/feedback_mail.dart';
import '../services/music.dart';
import '../state/guild_controller.dart';
import '../theme/telos_theme.dart';
import '../widgets/camp_controls.dart';
import '../widgets/expedition_widgets.dart';
import '../widgets/feedback_action.dart';
import '../widgets/guild_sigil.dart';
import '../widgets/management_widgets.dart';
import 'guild_identity_sheet.dart';
import 'onboarding_screen.dart';
import 'privacy_screen.dart';
import '../services/review_prompt.dart';
import '../widgets/sigil.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({
    super.key,
    this.files = const BackupFiles(),
    this.openMail = launchUrl,
    this.openStore = _openStore,
  });
  final BackupFiles files;
  final Future<bool> Function(Uri) openMail;

  /// Opens the App Store page; tests pass their own.
  final Future<bool> Function(Uri) openStore;

  /// In the App Store app itself, not a browser sheet.
  static Future<bool> _openStore(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  List<_BackupFile> _found = const [];
  String? _open;
  String? _loadError;
  String? _exportError;
  bool _loading = false;

  Future<void> _refresh() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final files = await widget.files.available();
      final found = await Future.wait(files.map((file) async {
        try {
          final text = await widget.files.read(file);
          return _BackupFile(
              _nameOf(file), Backup.inspect(text), Backup.decode(text));
        } catch (_) {
          return _BackupFile(_nameOf(file), null, null);
        }
      }));
      if (mounted) setState(() => _found = found);
    } catch (_) {
      if (mounted) {
        setState(() {
          _found = [];
          _loadError = 'Could not read local backups. Try refreshing the list.';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _pickError;

  /// For a backup saved anywhere the list cannot see: iCloud Drive, a folder
  /// of the player's own, a download. Goes to the same review as the list.
  Future<void> _pick() async {
    setState(() => _pickError = null);
    try {
      final picked = await widget.files.pick();
      if (picked == null || !mounted) return;
      final backup = _BackupFile(
          picked.name, Backup.inspect(picked.text), Backup.decode(picked.text));
      if (backup.info == null || backup.state == null) {
        setState(() => _pickError =
            '${picked.name} is not a Telos backup, or it is from a version '
                'this one cannot read.');
        return;
      }
      await showCampSheet(
          context, _RestoreReview(backup: backup, files: widget.files));
    } catch (_) {
      if (mounted) {
        setState(() => _pickError = 'Could not open that file. Try again, or '
            'move it into the Telos folder and refresh the list.');
      }
    }
  }

  Future<void> _export(BuildContext buttonContext) async {
    final box = buttonContext.findRenderObject() as RenderBox?;
    final origin =
        box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    setState(() => _exportError = null);
    try {
      await widget.files.export(context.read<GuildController>().g,
          sharePositionOrigin: origin);
      if (!mounted) return;
      campNotice(
          context, 'Backup written on this phone. Keep a copy outside Telos.');
    } catch (_) {
      if (mounted) {
        setState(() => _exportError =
            'Could not finish exporting. Check the local backups below before trying again.');
      }
    }
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<GuildController>();
    final g = c.g;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings & backup')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            const Text('Your guild, on this phone.', style: T.display),
            const SizedBox(height: 8),
            Text('Saved locally. No account or cloud sync.',
                style: T.secondary),
            const SizedBox(height: 24),
            ExpeditionPanel(
                child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GuildEmblem(sigil: g.guildSigil, size: 40),
                const SizedBox(height: 12),
                Text(g.guildName, style: T.title),
                const SizedBox(height: 6),
                Text(
                    'Guild level ${g.level} · ${expeditionCount(g.expeditions)}',
                    style: T.secondary),
                const SizedBox(height: 16),
                CampButton(
                  key: const Key('settings-identity'),
                  label: 'Edit guild name & sigil',
                  onPressed: () => showGuildIdentity(context, c),
                ),
              ],
            )),
            const SizedBox(height: 12),
            Material(
              color: T.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(3),
                side: const BorderSide(color: T.boundary),
              ),
              child: SwitchListTile(
                key: const Key('settings-music'),
                value: g.musicOn,
                onChanged: c.setMusic,
                activeThumbColor: T.amber,
                title: const Text('Camp music', style: T.body),
                subtitle: Text(
                    'At camp and on reports, with a chime when a squad comes '
                    'home. Never during a run. Plays under your own audio, '
                    'and the silent switch mutes it.\n'
                    '${CampMusic.credit}.',
                    style: T.secondary),
              ),
            ),
            if (c.runSounds.isNotEmpty) ...[
              const SizedBox(height: 8),
              // In a card of its own, like the camp music above it, so the
              // credits read as part of Settings rather than a loose note.
              Container(
                key: const Key('run-sound-credits'),
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: BoxDecoration(
                  color: T.card,
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(color: T.boundary),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Sounds for runs', style: T.body),
                    const SizedBox(height: 4),
                    Text(
                        'Chosen when you plan an expedition. They play with '
                        'your phone locked and fade out as the squad is due '
                        'home.',
                        style: T.secondary),
                    for (final sound in c.runSounds) ...[
                      const SizedBox(height: 4),
                      Text('${sound.credit}.', style: T.secondary),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            const _BreakSettings(),
            const SizedBox(height: 12),
            CampDisclosure(
              key: const Key('backup-disclosure'),
              title: 'Save & restore',
              summary: 'Export a copy or review a local backup',
              icon: CampMark.copy,
              expanded: _open == 'backup',
              onToggle: () {
                setState(() => _open = _open == 'backup' ? null : 'backup');
                if (_open == 'backup') _refresh();
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                          'Export your guild and focus history. Use the share sheet to keep a copy somewhere outside Telos.',
                          style: T.body),
                      const SizedBox(height: 16),
                      Builder(
                          builder: (buttonContext) => CampAction(
                                key: const Key('export-backup'),
                                label: 'Export a backup',
                                onPressed: () => _export(buttonContext),
                              )),
                      if (_exportError != null) ...[
                        const SizedBox(height: 12),
                        Text(_exportError!, style: T.secondary),
                      ],
                      const Divider(height: 32),
                      Text('LOCAL BACKUPS', style: T.label),
                      const SizedBox(height: 12),
                      Text(
                          'Backups in On My iPhone › Telos appear here, including exported copies. Saved one somewhere else, like iCloud Drive or a folder of your own? Choose it below.',
                          style: T.secondary),
                      const SizedBox(height: 16),
                      if (_loading)
                        Text('Reading backups…', style: T.secondary)
                      else if (_loadError != null)
                        Text(_loadError!, style: T.secondary)
                      else if (_found.isEmpty)
                        Text('No backup files found.', style: T.secondary)
                      else
                        for (final backup in _found) ...[
                          ListTile(
                            key: Key('backup-${backup.name}'),
                            contentPadding: EdgeInsets.zero,
                            title: Text(backup.info?.guild ?? backup.name,
                                style: T.body),
                            subtitle: Text(
                                backup.info == null
                                    ? 'Unreadable or unsupported Telos backup.'
                                    : 'Level ${backup.info!.level} · ${expeditionCount(backup.info!.expeditions)}\n'
                                        '${backup.info!.focusLabel} focus time\n${backup.name}',
                                style: T.secondary),
                            trailing: backup.info == null
                                ? null
                                : const Icon(Icons.chevron_right, color: T.dim),
                            onTap: backup.info == null || backup.state == null
                                ? null
                                : () => showCampSheet(
                                    context,
                                    _RestoreReview(
                                        backup: backup, files: widget.files)),
                          ),
                          const Divider(height: 16),
                        ],
                      const SizedBox(height: 12),
                      CampButton(
                        key: const Key('pick-backup'),
                        label: 'Choose a backup file',
                        onPressed: _pick,
                      ),
                      if (_pickError != null) ...[
                        const SizedBox(height: 8),
                        Text(_pickError!,
                            key: const Key('pick-error'), style: T.secondary),
                      ],
                      const SizedBox(height: 8),
                      CampButton(
                        key: const Key('refresh-backups'),
                        label: 'Refresh backups',
                        onPressed: _loading ? null : _refresh,
                      ),
                    ]),
              ),
            ),
            const SizedBox(height: 12),
            CampDisclosure(
              key: const Key('help-disclosure'),
              title: 'Help & about',
              summary: 'Feedback, rating, manual, privacy & licenses',
              icon: CampMark.reference,
              expanded: _open == 'help',
              onToggle: () =>
                  setState(() => _open = _open == 'help' ? null : 'help'),
              child: Column(children: [
                CampLink(
                  key: const Key('settings-manual'),
                  title: 'Field manual',
                  detail: 'Focus, Integrity and repeat dispatches',
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) =>
                              const OnboardingScreen(asReview: true))),
                ),
                CampLink(
                  key: const Key('settings-feedback'),
                  title: 'Send feedback',
                  detail: 'Email ${FeedbackMail.address}',
                  onTap: () =>
                      sendFeedback(context, g, openMail: widget.openMail),
                ),
                CampLink(
                  key: const Key('settings-rate'),
                  title: 'Rate Telos',
                  detail: 'A rating helps other people find it',
                  onTap: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final opened = await widget
                        .openStore(appStoreReviewUri)
                        .catchError((_) => false);
                    if (!opened) {
                      messenger.showSnackBar(const SnackBar(
                          content: Text('Could not open the App Store.')));
                    }
                  },
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                      'Your task notes and guild stay on this device unless you choose to export or share them. '
                      'Integrity measures time in Telos, not activity in other apps.',
                      style: T.secondary),
                ),
                CampLink(
                  key: const Key('settings-privacy'),
                  title: 'Privacy policy',
                  detail: 'What Telos keeps, and what it never sends',
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const PrivacyScreen())),
                ),
                CampLink(
                  key: const Key('settings-licenses'),
                  title: 'Open-source licenses',
                  detail: 'Fonts, music, sounds and software used in Telos',
                  onTap: () => showLicensePage(
                      context: context, applicationName: 'Telos'),
                ),
                const _BuildInfo(),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

String _nameOf(File file) => file.path.split(RegExp(r'[/\\]')).last;

class _BackupFile {
  const _BackupFile(this.name, this.info, this.state);
  final String name;
  final BackupInfo? info;
  final GuildState? state;
}

class _RestoreReview extends StatefulWidget {
  const _RestoreReview({required this.backup, required this.files});
  final _BackupFile backup;
  final BackupFiles files;

  @override
  State<_RestoreReview> createState() => _RestoreReviewState();
}

class _RestoreReviewState extends State<_RestoreReview> {
  bool _busy = false;
  String? _error;

  /// A guild with no expeditions has nothing in it to lose: a new install
  /// restoring from an old phone, or the fresh guild started after an
  /// unreadable save. A copy of it would only be clutter in the list.
  static bool _worthKeeping(GuildState g) => g.expeditions > 0;

  Future<void> _confirm(GuildController c) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final info = widget.backup.info!;
    String? kept;
    if (_worthKeeping(c.g)) {
      try {
        kept = await widget.files.keepBeforeRestore(c.g);
      } catch (_) {
        // The copy is the promise this screen makes. Without it, the guild
        // on this phone stays exactly as it is.
        if (mounted) {
          setState(() {
            _busy = false;
            _error = 'Could not keep a copy of ${c.g.guildName}, so nothing '
                'was replaced. Try again, or export it first.';
          });
        }
        return;
      }
    }
    await c.restore(widget.backup.state!);
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    campNotice(
        context,
        kept == null
            ? '${info.guild} restored.'
            : '${info.guild} restored. The guild it replaced is in Local '
                'backups.');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<GuildController>();
    final backup = widget.backup;
    final info = backup.info!;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const CampSheetHeader(title: 'Review restore'),
      const Text('Replace this guild?', style: T.display),
      const SizedBox(height: 12),
      Text(
          _worthKeeping(c.g)
              ? 'Restoring replaces the save on this phone. Telos keeps a '
                  'copy of the current guild in Local backups first, so you '
                  'can switch back.'
              : 'Restoring replaces the save on this phone.',
          key: const Key('restore-explainer'),
          style: T.body),
      const SizedBox(height: 24),
      Text('ON THIS PHONE', style: T.label),
      const SizedBox(height: 8),
      Text(c.g.guildName, style: T.title),
      Text(
          'Level ${c.g.level} · ${expeditionCount(c.g.expeditions)} · '
          '${c.g.totalFocusMinutes ~/ 60}h ${c.g.totalFocusMinutes % 60}m',
          style: T.secondary),
      const Divider(height: 32),
      Text('FROM THIS BACKUP', style: T.label),
      const SizedBox(height: 8),
      Text(info.guild, style: T.title),
      Text(
          'Level ${info.level} · ${expeditionCount(info.expeditions)} · ${info.focusLabel}',
          style: T.secondary),
      const SizedBox(height: 12),
      Text(backup.name, style: T.secondary),
      if (backup.state!.active != null ||
          backup.state!.pendingDebrief != null) ...[
        const SizedBox(height: 12),
        Text(
            'An in-progress session or pending return in this file will not reopen. Already-banked results are kept.',
            style: T.secondary),
      ],
      const SizedBox(height: 24),
      CampButton(
        label: 'Keep current guild',
        onPressed: () => Navigator.pop(context),
      ),
      const SizedBox(height: 12),
      CampAction(
        key: const Key('confirm-restore'),
        label: 'Replace guild with this backup',
        onPressed: _busy ? null : () => _confirm(c),
      ),
      if (_error != null) ...[
        const SizedBox(height: 8),
        Text(_error!, key: const Key('restore-error'), style: T.secondary),
      ],
    ]);
  }
}

class _BuildInfo extends StatelessWidget {
  const _BuildInfo();

  @override
  Widget build(BuildContext context) => FutureBuilder<PackageInfo>(
        future: PackageInfo.fromPlatform(),
        builder: (context, snap) => Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
              snap.hasData
                  ? 'Telos ${snap.data!.version} (${snap.data!.buildNumber})'
                  : 'Telos',
              style: T.secondary),
        ),
      );
}

/// Whether reports offer a break, and how long breaks and rounds are.
class _BreakSettings extends StatelessWidget {
  const _BreakSettings();

  @override
  Widget build(BuildContext context) {
    final c = context.watch<GuildController>();
    final prefs = c.g.breakPrefs;
    Widget choices(String label, String key, List<int> options, int value,
            String Function(int) text, BreakPrefs Function(int) pick) =>
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: T.secondary),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (final o in options)
                  ChoiceChip(
                    key: Key('$key-$o'),
                    label: Text(text(o)),
                    selected: value == o,
                    onSelected: (_) => c.setBreakPrefs(pick(o)),
                  ),
              ]),
            ],
          ),
        );
    return Material(
      key: const Key('settings-breaks-card'),
      color: T.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(3),
        side: const BorderSide(color: T.boundary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            key: const Key('settings-breaks'),
            value: prefs.on,
            onChanged: (on) => c.setBreakPrefs(prefs.copyWith(on: on)),
            activeThumbColor: T.amber,
            title: const Text('Breaks', style: T.body),
            subtitle: Text(
                'A report can offer a break, with one notice when it ends. '
                'Breaks never touch Integrity, and stopping costs nothing.',
                style: T.secondary),
          ),
          if (prefs.on) ...[
            choices('Short break', 'break-short', kShortBreakChoices,
                prefs.shortMinutes, (m) => '$m min',
                (m) => prefs.copyWith(shortMinutes: m)),
            choices('Long break', 'break-long', kLongBreakChoices,
                prefs.longMinutes, (m) => '$m min',
                (m) => prefs.copyWith(longMinutes: m)),
            choices('Long break after', 'break-rounds', kRoundChoices,
                prefs.rounds, (n) => '$n rounds',
                (n) => prefs.copyWith(rounds: n)),
          ],
        ],
      ),
    );
  }
}
