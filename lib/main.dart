import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const FieldVisitsApp());

class Visit {
  Visit({
    required this.id,
    required this.shop,
    required this.outcome,
    required this.note,
    required this.createdAt,
    this.synced = false,
  });
  final String id, shop, outcome, note;
  final DateTime createdAt;
  bool synced;
  Map<String, Object?> toJson() => {
    'id': id,
    'shop': shop,
    'outcome': outcome,
    'note': note,
    'createdAt': createdAt.toIso8601String(),
    'synced': synced,
  };
  factory Visit.fromJson(Map<String, dynamic> j) => Visit(
    id: j['id'],
    shop: j['shop'],
    outcome: j['outcome'],
    note: j['note'],
    createdAt: DateTime.parse(j['createdAt']),
    synced: j['synced'] ?? false,
  );
}

class VisitStore {
  static const key = 'field_visits_v1';
  Future<List<Visit>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((e) => Visit.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> save(List<Visit> visits) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      key,
      jsonEncode(visits.map((v) => v.toJson()).toList()),
    );
  }
}

class SyncStub {
  Future<void> send(Visit visit) async {
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (visit.shop.toLowerCase().contains('[fail]')) {
      throw Exception('Simulated sync failure');
    }
  }
}

class FieldVisitsApp extends StatelessWidget {
  const FieldVisitsApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Field Visits',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xff13745c),
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: const Color(0xfff4f6f3),
      useMaterial3: true,
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xfff4f6f3),
        surfaceTintColor: Colors.transparent,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 17,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xffdfe5df)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xffdfe5df)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xff13745c), width: 1.7),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
    ),
    home: const VisitsPage(),
  );
}

class VisitsPage extends StatefulWidget {
  const VisitsPage({super.key});
  @override
  State<VisitsPage> createState() => _VisitsPageState();
}

class _VisitsPageState extends State<VisitsPage> {
  final store = VisitStore();
  final sync = SyncStub();
  List<Visit> visits = [];
  bool loading = true;
  bool syncingAll = false;
  final Set<String> syncingVisits = {};
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final results = await Future.wait([
      store.load(),
      Future<void>.delayed(const Duration(milliseconds: 850)),
    ]);
    visits = results.first as List<Visit>;
    if (mounted) setState(() => loading = false);
  }

  Future<void> _persist() => store.save(visits);
  Future<void> _add(Visit v) async {
    setState(() {
      visits.insert(0, v);
    });
    await _persist();
    _sync(v);
  }

  Future<bool> _sync(Visit v) async {
    if (syncingVisits.contains(v.id)) return false;
    syncingVisits.add(v.id);
    if (mounted) setState(() {});
    var succeeded = false;
    try {
      await sync.send(v);
      v.synced = true;
      succeeded = true;
    } catch (_) {
      v.synced = false;
    } finally {
      syncingVisits.remove(v.id);
    }
    if (mounted) setState(() {});
    await _persist();
    return succeeded;
  }

  Future<void> _retryPending() async {
    if (syncingAll) return;
    final pending = visits.where((v) => !v.synced).toList();
    if (pending.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Everything is already synced.')),
      );
      return;
    }
    setState(() => syncingAll = true);
    var successes = 0;
    for (final visit in pending) {
      if (await _sync(visit)) successes++;
    }
    if (!mounted) return;
    setState(() => syncingAll = false);
    final failed = pending.length - successes;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(
          failed == 0
              ? '${successes == 1 ? 'Visit' : 'All $successes visits'} synced successfully.'
              : '$successes synced · $failed still pending. Tap sync to retry.',
        ),
      ),
    );
  }

  String get today =>
      '${DateTime.now().day} ${_month(DateTime.now().month)} ${DateTime.now().year}';
  String _month(int n) => const [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ][n - 1];
  @override
  Widget build(BuildContext context) {
    final todays = visits
        .where((v) => DateUtils.isSameDay(v.createdAt, DateTime.now()))
        .toList();
    return Scaffold(
      appBar: loading
          ? null
          : AppBar(
              title: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xffdcefe7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.storefront_rounded,
                      color: Color(0xff13745c),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Field visits',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: syncingAll
                      ? 'Syncing pending visits'
                      : 'Retry all pending',
                  onPressed: syncingAll ? null : _retryPending,
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    transitionBuilder: (child, animation) => RotationTransition(
                      turns: animation,
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: syncingAll
                        ? const SizedBox(
                            key: ValueKey('syncing'),
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.2),
                          )
                        : const Icon(Icons.sync_rounded, key: ValueKey('idle')),
                  ),
                ),
              ],
            ),
      floatingActionButton: loading
          ? null
          : FloatingActionButton.extended(
              onPressed: _newVisit,
              backgroundColor: const Color(0xff13745c),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Log visit'),
            ),
      body: loading
          ? const _LaunchSplash()
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                children: [
                  _overview(
                    context,
                    todays.length,
                    todays.where((v) => !v.synced).length,
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Text(
                        'TODAY',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1.5,
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Divider(color: Colors.grey.shade300)),
                      const SizedBox(width: 8),
                      Text(
                        '${todays.length}',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (todays.isEmpty)
                    _empty(context)
                  else
                    ...todays.asMap().entries.map(
                      (e) => _animatedVisit(e.key, e.value),
                    ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xffe8f2ed),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.cloud_done_outlined,
                          size: 19,
                          color: Color(0xff13745c),
                        ),
                        SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            'Offline ready  ·  Saved on this device and queued to sync.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xff365b4c),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: Text(
                      'TAKE-HOME CONCEPT · ID8NXT',
                      style: TextStyle(
                        color: Colors.blueGrey.shade400,
                        fontSize: 10,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _overview(BuildContext context, int count, int pending) => Container(
    padding: const EdgeInsets.fromLTRB(18, 17, 18, 16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xffe1e6e1)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.calendar_today_rounded,
              size: 15,
              color: Colors.grey.shade600,
            ),
            const SizedBox(width: 8),
            Text(
              today,
              style: TextStyle(
                color: Colors.grey.shade700,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            Icon(
              pending == 0
                  ? Icons.cloud_done_outlined
                  : Icons.cloud_upload_outlined,
              size: 16,
              color: pending == 0
                  ? const Color(0xff13745c)
                  : const Color(0xffa65a2a),
            ),
            const SizedBox(width: 5),
            Text(
              pending == 0 ? 'All synced' : '$pending pending',
              style: TextStyle(
                color: pending == 0
                    ? const Color(0xff13745c)
                    : const Color(0xffa65a2a),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 15),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '$count',
              style: const TextStyle(
                fontSize: 34,
                height: 1,
                fontWeight: FontWeight.w800,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(width: 10),
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                count == 1 ? 'visit logged today' : 'visits logged today',
                style: TextStyle(color: Colors.grey.shade700, fontSize: 14),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _animatedVisit(int index, Visit v) => TweenAnimationBuilder<double>(
    key: ValueKey(v.id),
    tween: Tween(begin: 0, end: 1),
    duration: Duration(milliseconds: 300 + index * 70),
    curve: Curves.easeOutCubic,
    builder: (context, t, child) => Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: child),
    ),
    child: _visitCard(v),
  );

  Widget _empty(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 22),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xffe5e8e3)),
    ),
    child: Column(
      children: [
        Container(
          width: 58,
          height: 58,
          decoration: const BoxDecoration(
            color: Color(0xffe8f2ed),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.add_business_rounded,
            size: 26,
            color: Color(0xff13745c),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'No visits yet',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 5),
        Text(
          'Your route is ready. Add the first stop and keep moving.',
          style: TextStyle(color: Colors.grey.shade600),
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
  Widget _visitCard(Visit v) => Card(
    margin: const EdgeInsets.only(bottom: 11),
    elevation: 0,
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: Color(0xffe8eae6)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  v.shop,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                  ),
                ),
              ),
              _syncBadge(v),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.flag_outlined, size: 16),
              const SizedBox(width: 6),
              Text(v.outcome),
              const Spacer(),
              Text(
                TimeOfDay.fromDateTime(v.createdAt).format(context),
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
              ),
            ],
          ),
          if (v.note.isNotEmpty) ...[
            const SizedBox(height: 9),
            Text(v.note, style: TextStyle(color: Colors.grey.shade700)),
          ],
          if (!v.synced)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: syncingVisits.contains(v.id) ? null : () => _sync(v),
                icon: syncingVisits.contains(v.id)
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded, size: 17),
                label: Text(
                  syncingVisits.contains(v.id) ? 'Syncing…' : 'Retry sync',
                ),
              ),
            ),
        ],
      ),
    ),
  );
  Widget _syncBadge(Visit v) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: v.synced ? const Color(0xffe6f4ee) : const Color(0xffffeee5),
      borderRadius: BorderRadius.circular(30),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          v.synced ? Icons.check_circle : Icons.schedule,
          size: 14,
          color: v.synced ? const Color(0xff16734f) : const Color(0xffa55321),
        ),
        const SizedBox(width: 4),
        Text(
          v.synced ? 'Synced' : 'Pending',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: v.synced ? const Color(0xff16734f) : const Color(0xffa55321),
          ),
        ),
      ],
    ),
  );
  Future<void> _newVisit() async {
    final v = await Navigator.of(context).push<Visit>(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 360),
        pageBuilder: (_, animation, secondary) => const NewVisitPage(),
        transitionsBuilder: (_, animation, secondary, child) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, .035), end: Offset.zero)
                .animate(
                  CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                  ),
                ),
            child: child,
          ),
        ),
      ),
    );
    if (v != null) _add(v);
  }
}

class _LaunchSplash extends StatelessWidget {
  const _LaunchSplash();

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: [Color(0xff103f35), Color(0xff13745c), Color(0xff21866a)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
    child: Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: .88, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutBack,
        builder: (context, scale, child) => Transform.scale(
          scale: scale,
          child: Opacity(
            opacity: ((scale - .88) / .12).clamp(0, 1),
            child: child,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .13),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: Colors.white.withValues(alpha: .22)),
              ),
              child: const Icon(
                Icons.storefront_rounded,
                size: 40,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'Field visits',
              style: TextStyle(
                color: Colors.white,
                fontSize: 25,
                fontWeight: FontWeight.w800,
                letterSpacing: -.4,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Your route. Ready offline.',
              style: TextStyle(
                color: Color(0xffd0e8dd),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white.withValues(alpha: .78),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class NewVisitPage extends StatefulWidget {
  const NewVisitPage({super.key});
  @override
  State<NewVisitPage> createState() => _NewVisitPageState();
}

class _NewVisitPageState extends State<NewVisitPage> {
  final form = GlobalKey<FormState>();
  final shop = TextEditingController(), note = TextEditingController();
  String outcome = 'Order placed';
  final outcomes = const [
    'Order placed',
    'Follow-up needed',
    'No answer',
    'Other',
  ];
  @override
  void dispose() {
    shop.dispose();
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      title: const Text(
        'Log a visit',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      centerTitle: true,
    ),
    body: SafeArea(
      child: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xffe5eee8),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.edit_location_alt_rounded,
                  size: 21,
                  color: Color(0xff13745c),
                ),
              ),
            ),
            const SizedBox(height: 13),
            Text(
              'New visit',
              style: Theme.of(
                context,
              ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Record the shop and how it went.',
              style: TextStyle(color: Colors.grey.shade700),
            ),
            const SizedBox(height: 22),
            const Text(
              'Shop name',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: shop,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'e.g. Corner Market',
                prefixIcon: Icon(Icons.storefront_outlined),
              ),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Enter a shop name' : null,
            ),
            const SizedBox(height: 20),
            const Text(
              'Outcome',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 2,
              children: outcomes
                  .map(
                    (item) => ChoiceChip(
                      label: Text(item),
                      selected: item == outcome,
                      showCheckmark: true,
                      selectedColor: const Color(0xffdcefe7),
                      side: BorderSide(
                        color: item == outcome
                            ? const Color(0xff13745c)
                            : const Color(0xffdfe5df),
                      ),
                      onSelected: (_) => setState(() => outcome = item),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 20),
            const Text(
              'Note (optional)',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: note,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Add details about this visit',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 28),
            const SizedBox(height: 4),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check_rounded),
              label: const Text('Save visit'),
            ),
          ],
        ),
      ),
    ),
  );
  void _save() {
    if (!form.currentState!.validate()) return;
    Navigator.pop(
      context,
      Visit(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        shop: shop.text.trim(),
        outcome: outcome,
        note: note.text.trim(),
        createdAt: DateTime.now(),
      ),
    );
  }
}
