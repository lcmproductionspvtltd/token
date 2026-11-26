// The owner makes a token by hand (a walk-in, or a booking by phone): the branch, the services, who does
// each one (or the first free staff member) and – when appointments are on – a later date and time.

import 'package:bquee_shared/core/format.dart';
import 'package:bquee_shared/core/json.dart';
import 'package:bquee_shared/ui/icons.dart';
import 'package:bquee_shared/ui/theme.dart';
import 'package:bquee_shared/ui/widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/session.dart';
import '../common.dart';

/// Opens the form with the owner's data (branches, services, staff). True when a token was made.
Future<bool> openOwnerNewToken(BuildContext context, Json d) async =>
    await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute<bool>(builder: (_) => OwnerNewTokenScreen(d: d))) ??
    false;

class OwnerNewTokenScreen extends StatefulWidget {
  final Json d;
  const OwnerNewTokenScreen({super.key, required this.d});

  @override
  State<OwnerNewTokenScreen> createState() => _OwnerNewTokenScreenState();
}

class _OwnerNewTokenScreenState extends State<OwnerNewTokenScreen> {
  final name = TextEditingController();
  final mobile = TextEditingController();

  /// serviceId → staffId ('any' = the first free staff member)
  final Map<String, String> picked = {};
  late String branchId;
  DateTime? appt; // null = now
  bool busy = false;
  String error = '';

  Json get d => widget.d;
  List<Json> get branches => d.l('branches').where((b) => b.b('active', true)).toList();
  bool get canBookLater => d.m('features').b('appointments', true);
  String get cur => d.m('salon').s('currency', '₹');

  @override
  void initState() {
    super.initState();
    branchId = branches.isEmpty ? '' : branches.first.s('id');
  }

  @override
  void dispose() {
    name.dispose();
    mobile.dispose();
    super.dispose();
  }

  List<Json> get team =>
      d.l('staff').where((st) => st.b('active', true) && st.s('branchId') == branchId).toList();

  List<Json> get services => d
      .l('services')
      .where(
        (x) =>
            x.b('active', true) &&
            (x.ls('branchIds').isEmpty || x.ls('branchIds').contains(branchId)) &&
            team.any((st) => st.ls('serviceIds').contains(x.s('id'))),
      )
      .toList();

  double priceAt(Json x) {
    final own = x['branchPrices'];
    return own is Map && own[branchId] is num ? (own[branchId] as num).toDouble() : x.d('price');
  }

  /// Now: staff who are online. A later time: anyone at the branch who does the service.
  List<Json> whoCanDo(Json x) => team
      .where((st) => st.ls('serviceIds').contains(x.s('id')) && (appt != null || st.b('online', true)))
      .toList();

  Future<void> _pickAppointment() async {
    final now = DateTime.now();
    final start = appt ?? now.add(const Duration(hours: 1));
    final day = await showDatePicker(
      context: context,
      initialDate: DateTime(start.year, start.month, start.day),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 90)),
      helpText: 'Appointment date',
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(start),
      helpText: 'Appointment time',
    );
    if (time == null || !mounted) return;
    setState(() => appt = DateTime(day.year, day.month, day.day, time.hour, time.minute));
  }

  Future<void> _create() async {
    if (name.text.trim().isEmpty) return setState(() => error = 'Enter the customer’s name.');
    final ids = picked.keys.where((id) => services.any((x) => x.s('id') == id)).toList();
    if (ids.isEmpty) return setState(() => error = 'Choose at least one service.');
    setState(() {
      busy = true;
      error = '';
    });
    final r = await runAction(
      context,
      () => session.api.post('/api/owner/tokens', {
        'branchId': branchId,
        'name': name.text.trim(),
        'mobile': mobile.text.trim(),
        'items': [
          for (final id in ids) {'serviceId': id, 'staffId': picked[id]},
        ],
        if (appt != null) 'appointmentAt': appt!.toUtc().toIso8601String(),
      }),
      done: null,
    );
    if (!mounted) return;
    setState(() => busy = false);
    if (r is Map) {
      final t = asJson(r['token']);
      toast(
        context,
        'Token ${tokenNo(t)} ${appt != null ? 'booked' : 'created'} for ${t.m('customer').s('name')}',
      );
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = brandOf(context);
    final list = services;
    return Scaffold(
      backgroundColor: Tk.canvas,
      appBar: AppBar(
        leading: IconButton(
          icon: const AppIcon('back', size: 22),
          onPressed: () => Navigator.pop(context),
          tooltip: 'Back',
        ),
        title: const Text('New token'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          if (branches.length > 1) ...[
            FilterDropdown<String>(
              label: 'Branch',
              icon: 'pin',
              options: {for (final br in branches) br.s('id'): br.s('name')},
              value: branchId,
              onChanged: (v) => setState(() {
                branchId = v;
                picked.clear();
              }),
            ),
            const SizedBox(height: 14),
          ],
          FieldX('Customer name', name, required: true, icon: 'user', caps: TextCapitalization.words),
          FieldX(
            'Mobile',
            mobile,
            icon: 'phone',
            keyboard: TextInputType.phone,
            helper: 'Optional – for the customer’s token page.',
          ),
          if (canBookLater) ...[
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    avatar: const AppIcon('clock', size: 16),
                    label: const Text('Now'),
                    selected: appt == null,
                    // Back to now: offline staff can't be chosen, so everyone goes back to "first free".
                    onSelected: (_) => setState(() {
                      appt = null;
                      picked.updateAll((_, _) => 'any');
                    }),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ChoiceChip(
                    avatar: const AppIcon('calendar', size: 16),
                    label: const Text('Appointment'),
                    selected: appt != null,
                    onSelected: (_) => _pickAppointment(),
                  ),
                ),
              ],
            ),
            if (appt != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  children: [
                    Expanded(child: ApptPill({'appointmentAt': appt!.millisecondsSinceEpoch})),
                    TextButton(onPressed: _pickAppointment, child: const Text('Change')),
                  ],
                ),
              ),
            const SizedBox(height: 8),
          ],
          const SectionTitle('Services'),
          if (list.isEmpty)
            const AppCard(
              child: EmptyState(
                icon: 'tag',
                title: 'No services here yet',
                text: 'Link staff at this branch to services first (Staff → edit).',
              ),
            )
          else
            for (final x in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CheckboxListTile(
                      value: picked.containsKey(x.s('id')),
                      onChanged: (on) => setState(
                        () => on == true ? picked[x.s('id')] = 'any' : picked.remove(x.s('id')),
                      ),
                      activeColor: b.c,
                      tileColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: picked.containsKey(x.s('id')) ? b.c : Tk.line),
                      ),
                      title: Text(x.s('name'), style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${x.i('duration')} min · ${money(priceAt(x), cur)}'),
                    ),
                    if (picked.containsKey(x.s('id')))
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 0, 0),
                        child: FilterDropdown<String>(
                          label: 'Staff',
                          icon: 'users',
                          options: {
                            'any': whoCanDo(x).isEmpty ? 'No one online now' : 'First free staff',
                            for (final st in whoCanDo(x))
                              st.s('id'): st.b('online', true) ? st.s('name') : '${st.s('name')} (offline now)',
                          },
                          value: picked[x.s('id')]!,
                          onChanged: (v) => setState(() => picked[x.s('id')] = v),
                        ),
                      ),
                  ],
                ),
              ),
          if (error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(error, style: const TextStyle(color: Tk.badFg, fontWeight: FontWeight.w600)),
            ),
          const SizedBox(height: 14),
          Btn(
            appt != null ? 'Book appointment' : 'Create token',
            icon: 'plus',
            busy: busy,
            expand: true,
            onPressed: list.isEmpty ? null : _create,
          ),
        ],
      ),
    );
  }
}
