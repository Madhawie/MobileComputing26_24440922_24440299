import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/phone_number.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/widgets.dart';
import '../../phm/forms/form_page.dart';
import '../../phm/forms/form_rules.dart';
import '../area_field.dart';

/// C5 · New staff account: PHM (with her area) or supervisor. Needs signal;
/// the person then signs in with an SMS code and sets a PIN.
class AddStaffScreen extends StatefulWidget {
  const AddStaffScreen({super.key, this.knownAreas = const []});

  /// Areas seen in this division's records, offered for a PHM.
  final List<String> knownAreas;

  @override
  State<AddStaffScreen> createState() => _AddStaffScreenState();
}

class _AddStaffScreenState extends State<AddStaffScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _area = TextEditingController();
  String _role = 'phm';
  String? _message;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _area]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _create() async {
    setState(() => _message = null);
    if (!_form.currentState!.validate()) return;
    final t = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await context.read<ApiClient>().createStaff(
        name: _name.text.trim(),
        phone: PhoneNumber.normalise(_phone.text)!,
        role: _role,
        areaId: _role == 'phm' ? _area.text.trim().toLowerCase() : null,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.accountCreated)));
      context.pop(true);
    } on NetworkFailure {
      setState(() => _message = t.staffNeedsSignal);
    } on HttpFailure catch (f) {
      setState(() => _message = f.code == 'PHONE_ALREADY_REGISTERED' ? t.phoneHasAccount : '${f.code}: ${f.message}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final rules = FormRules(t);
    final mohId = context.read<AuthController>().session?.user.mohId ?? '';
    final example = widget.knownAreas.firstOrNull ?? '$mohId-east';

    return FormPage(
      title: t.addStaffAccount,
      formKey: _form,
      message: _message,
      fields: [
        Text(t.roleLabel, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14)),
        ChoiceToggle<String>(
          options: [ChoiceOption('phm', t.staffRolePhm), ChoiceOption('supervisor', t.staffRoleSupervisor)],
          selected: _role,
          onChanged: (v) => setState(() => _role = v),
        ),
        if (_role == 'supervisor') Text(t.supervisorHelp, style: Theme.of(context).textTheme.bodySmall),
        LabeledField(label: t.fullName, controller: _name, validator: rules.required),
        LabeledField(
          label: t.mobileNumber,
          controller: _phone,
          prefixText: '+94 ',
          hint: '71 555 0192',
          keyboardType: TextInputType.phone,
          validator: (v) => PhoneNumber.normalise(v ?? '') == null ? t.invalidPhone : null,
        ),
        if (_role == 'phm') AreaField(controller: _area, mohId: mohId, knownAreas: widget.knownAreas, example: example),
        StatusBanner(kind: StatusKind.warn, message: t.staffFirstSignIn),
      ],
      buttons: [PrimaryButton(label: t.createAccount, loading: _busy, onPressed: _create)],
    );
  }
}
