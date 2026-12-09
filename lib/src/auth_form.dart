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

  @override
  void dispose() {
    for (final controller in [name, email, password]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> submit() => run(() async {
    final response = await api(register ? 'register' : 'login', {
      'role': widget.role,
      'email': email.text.trim(),
      'password': password.text,
      if (register) 'name': name.text,
    });
    if (mounted) await widget.onSignedIn(response['user'] as Json);
  });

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
                        issue = null;
                      }),
              ),
              const SizedBox(height: 16),
              if (register) ...[
                TextField(
                  controller: name,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  decoration: const InputDecoration(
                    labelText: 'Full name',
                    helperText: '2–15 characters, with at least two letters',
                    helperMaxLines: 2,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: 'Email address'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: password,
                obscureText: true,
                autofillHints: [
                  register ? AutofillHints.newPassword : AutofillHints.password,
                ],
                decoration: InputDecoration(
                  labelText: 'Password',
                  helperText: register
                      ? '8–15 characters, a symbol such as ! or @, and no leading spaces'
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
