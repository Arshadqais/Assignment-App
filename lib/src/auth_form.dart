part of '../main.dart';

/// Collects credentials for sign-in or registration in the selected portal.
class AuthForm extends StatefulWidget {
  const AuthForm({super.key, required this.role, required this.onSignedIn});
  final String role;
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

  String? get nameError {
    final value = name.text;
    if (!RegExp(r'^\p{L}', unicode: true).hasMatch(value)) {
      return 'Start your name with a letter.';
    }
    if (!RegExp(
      r"^\p{L}[\p{L}\p{M}]*(?:[ '’-]\p{L}[\p{L}\p{M}]*)*$",
      unicode: true,
    ).hasMatch(value.trimRight())) {
      return 'Use letters, spaces, hyphens or apostrophes. No numbers.';
    }
    if (value.trimRight().runes.length < 3 ||
        value.trimRight().runes.length > 30) {
      return 'Use 3–30 characters.';
    }
    return null;
  }

  String? get emailError {
    final value = email.text;
    if (value.trimLeft() != value) {
      return 'Start your email without a space.';
    }
    if (value.runes.length > 20) return 'Use at most 20 characters.';
    if (!RegExp(
      r'^[^@\s]+@[^@\s]+\.com$',
      caseSensitive: false,
    ).hasMatch(value)) {
      return 'Enter an email with @ that ends in .com.';
    }
    return null;
  }

  String? get passwordError {
    final value = password.text;
    if (value.isNotEmpty && value.trimLeft() != value) {
      return 'Start your password without a space.';
    }
    if (value.runes.length < 8 ||
        value.runes.length > 128 ||
        !RegExp(r'[A-Z]').hasMatch(value) ||
        !RegExp(r'[0-9]').hasMatch(value) ||
        !RegExp(
          r"""[!"#$%&'()*+,\-./:;<=>?@\[\\\]^_`{|}~]""",
        ).hasMatch(value)) {
      return 'Use 8–128 characters with a capital letter, a number and a symbol.';
    }
    return null;
  }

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
                const SizedBox(height: 12),
              ],
              if (register) ...[
                const Text('Example: example@gmail.com'),
                const SizedBox(height: 4),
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
