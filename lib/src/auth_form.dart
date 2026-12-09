part of '../main.dart';

/// Collects credentials for sign-in or registration in the selected portal.
class AuthForm extends StatefulWidget {
  const AuthForm({
    super.key,
    required this.role,
    required this.onRoleChanged,
    required this.onSignedIn,
  });
  final String role;
  final ValueChanged<String> onRoleChanged;
  final Future<void> Function(Json) onSignedIn;

  @override
  State<AuthForm> createState() => _AuthFormState();
}

/// Owns the input controllers, submits authentication requests, and reports errors.
class _AuthFormState extends State<AuthForm> with RequestState<AuthForm> {
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  bool register = false;
  bool showPassword = false;
  bool validateAll = false;
  final edited = <TextEditingController>{};

  bool startsWithLetter(String value) =>
      RegExp(r'^\p{L}', unicode: true).hasMatch(value);
  bool noLeadingWhitespace(String value) => value.trimLeft() == value;
  bool validNameCharacters(String value) => RegExp(
    r"^\p{L}[\p{L}\p{M}]*(?:[ '’-]\p{L}[\p{L}\p{M}]*)*$",
    unicode: true,
  ).hasMatch(value.trimRight());
  bool noNameNumbers(String value) =>
      !RegExp(r'\p{N}', unicode: true).hasMatch(value);
  bool uppercase(String value) => RegExp(r'[A-Z]').hasMatch(value);
  bool number(String value) => RegExp(r'[0-9]').hasMatch(value);
  bool symbol(String value) =>
      RegExp(r"""[!"#$%&'()*+,\-./:;<=>?@\[\\\]^_`{|}~]""").hasMatch(value);

  String? get nameError {
    final value = name.text;
    if (!noLeadingWhitespace(value)) return 'Name cannot start with a space.';
    if (!noNameNumbers(value)) return 'Name must not contain numbers.';
    if (!startsWithLetter(value)) return 'Start your name with a letter.';
    if (!validNameCharacters(value))
      return 'Use letters, spaces, hyphens or apostrophes.';
    final length = value.trimRight().runes.length;
    return length < 3 || length > 30 ? 'Use 3–30 characters.' : null;
  }

  String? get emailError {
    final value = email.text;
    if (!noLeadingWhitespace(value)) return 'Start your email without a space.';
    if (value.runes.length > 254 ||
        !RegExp(
          r'^[^@\s]+@(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z]{2,63}$',
        ).hasMatch(value)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  String? get passwordError {
    final value = password.text;
    if (!noLeadingWhitespace(value))
      return 'Start your password without a space.';
    if (value.runes.length < 8 ||
        value.runes.length > 128 ||
        !uppercase(value) ||
        !number(value) ||
        !symbol(value)) {
      return 'Use 8–128 characters with a capital letter, a number and a symbol.';
    }
    return null;
  }

  Widget checklist(List<(String, bool)> items) => Wrap(
    spacing: 12,
    runSpacing: 4,
    children: [
      for (final (label, passed) in items)
        Text(
          '${passed ? "✓" : "○"} $label',
          style: TextStyle(color: passed ? const Color(0xff167344) : muted),
        ),
    ],
  );

  void fieldChanged(TextEditingController controller) {
    if (register) setState(() => edited.add(controller));
  }

  String? fieldError(TextEditingController controller, String? error) =>
      register && (validateAll || edited.contains(controller)) ? error : null;

  @override
  void dispose() {
    for (final controller in [name, email, password]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (register &&
        (nameError != null || emailError != null || passwordError != null)) {
      setState(() => validateAll = true);
      return;
    }
    await run(() async {
      final response = await api(register ? 'register' : 'login', {
        'role': widget.role,
        'email': register ? email.text : email.text.trim(),
        'password': password.text,
        if (register) 'name': name.text,
      });
      if (mounted) await widget.onSignedIn(response['user'] as Json);
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      StudioBanner(
        heading: widget.role == 'teacher' ? 'Teacher portal' : 'Student portal',
        caption: register
            ? 'Create your Assignment Studio account.'
            : 'Sign in to your Assignment Studio account.',
      ),
      const SizedBox(height: 12),
      Panel(
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'student',
                    icon: Icon(Icons.school_outlined, size: 20),
                    label: Text('Student'),
                  ),
                  ButtonSegment(
                    value: 'teacher',
                    icon: Icon(Icons.groups_outlined, size: 20),
                    label: Text('Teacher'),
                  ),
                ],
                selected: {widget.role},
                style: ButtonStyle(
                  minimumSize: const WidgetStatePropertyAll(Size(0, 52)),
                  textStyle: const WidgetStatePropertyAll(
                    TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  side: const WidgetStatePropertyAll(
                    BorderSide(color: accent, width: 1.5),
                  ),
                  backgroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.disabled)) return null;
                    return states.contains(WidgetState.selected)
                        ? accent
                        : const Color(0xffedf5ff);
                  }),
                  foregroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.disabled)) return null;
                    return states.contains(WidgetState.selected)
                        ? Colors.white
                        : ink;
                  }),
                ),
                onSelectionChanged: pending
                    ? null
                    : (values) {
                        setState(() {
                          issue = null;
                          showPassword = false;
                        });
                        widget.onRoleChanged(values.single);
                      },
              ),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.login_rounded, size: 18),
                    label: Text('Sign in'),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.person_add_outlined, size: 18),
                    label: Text('Create account'),
                  ),
                ],
                selected: {register},
                showSelectedIcon: false,
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.disabled)) return null;
                    return states.contains(WidgetState.selected)
                        ? accent
                        : const Color(0xffedf5ff);
                  }),
                  foregroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.disabled)) return null;
                    return states.contains(WidgetState.selected)
                        ? Colors.white
                        : ink;
                  }),
                  side: const WidgetStatePropertyAll(
                    BorderSide(color: Color(0xff9db8dc)),
                  ),
                  textStyle: const WidgetStatePropertyAll(
                    TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                onSelectionChanged: pending
                    ? null
                    : (values) => setState(() {
                        register = values.single;
                        validateAll = false;
                        showPassword = false;
                        issue = null;
                      }),
              ),
              const SizedBox(height: 16),
              if (register) ...[
                TextField(
                  controller: name,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  onChanged: (_) => fieldChanged(name),
                  decoration: InputDecoration(
                    errorText: fieldError(name, nameError),
                    errorMaxLines: 2,
                    labelText: 'Full name',
                    helperText:
                        '3–30 characters. Start with a letter and use no numbers.',
                    helperMaxLines: 2,
                  ),
                ),
                checklist([
                  ('Starts with a letter', startsWithLetter(name.text)),
                  (
                    'No numbers',
                    name.text.isNotEmpty && noNameNumbers(name.text),
                  ),
                  ('Valid name characters', validNameCharacters(name.text)),
                  (
                    'At least three characters',
                    name.text.trimRight().runes.length >= 3,
                  ),
                  (
                    'No leading spaces',
                    name.text.isNotEmpty && noLeadingWhitespace(name.text),
                  ),
                ]),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: email,
                onChanged: (_) => fieldChanged(email),
                // Browser email inputs strip leading spaces before onChanged.
                keyboardType: register
                    ? TextInputType.text
                    : TextInputType.emailAddress,
                autocorrect: false,
                enableSuggestions: false,
                autofillHints: const [AutofillHints.email],
                decoration: InputDecoration(
                  labelText: 'Email address',
                  hintText: 'example@gmail.com',
                  errorText: fieldError(email, emailError),
                  errorMaxLines: 2,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: password,
                obscureText: !showPassword,
                onChanged: (_) => fieldChanged(password),
                autofillHints: [
                  register ? AutofillHints.newPassword : AutofillHints.password,
                ],
                decoration: InputDecoration(
                  labelText: 'Password',
                  errorText: fieldError(password, passwordError),
                  errorMaxLines: 3,
                  suffixIcon: IconButton(
                    tooltip: showPassword ? 'Hide password' : 'Show password',
                    icon: Icon(
                      showPassword ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () =>
                        setState(() => showPassword = !showPassword),
                  ),
                  helperText: register
                      ? '8–128 characters with a capital letter, a number and a symbol'
                      : null,
                  helperMaxLines: 2,
                ),
                onSubmitted: pending ? null : (_) => submit(),
              ),
              const SizedBox(height: 12),
              if (register)
                checklist([
                  (
                    'At least eight characters',
                    password.text.runes.length >= 8,
                  ),
                  ('Uppercase letter', uppercase(password.text)),
                  ('Number', number(password.text)),
                  ('Special symbol', symbol(password.text)),
                  (
                    'No leading spaces',
                    password.text.isNotEmpty &&
                        noLeadingWhitespace(password.text),
                  ),
                ]),
              status(),
              FilledButton(
                onPressed: pending ? null : submit,
                child: Text(register ? 'Create account' : 'Sign in'),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
