import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

part 'src/api.dart';
part 'src/theme.dart';
part 'src/studio.dart';
part 'src/assessment_tile.dart';
part 'src/studio_banner.dart';
part 'src/auth_form.dart';
part 'src/class_dashboard.dart';
part 'src/class_dialog.dart';
part 'src/form_widgets.dart';
part 'src/publish_form.dart';
part 'src/submission_form.dart';
part 'src/code_suggestions.dart';
part 'src/review_form.dart';
part 'src/feedback_view.dart';
part 'src/portal_reports.dart';
part 'src/annotated_answer.dart';

void main() => runApp(const AssignmentApp());

class AssignmentApp extends StatelessWidget {
  const AssignmentApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Assignment Studio',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: accent, primary: accent),
      scaffoldBackgroundColor: canvas,
      textTheme: ThemeData.light().textTheme.apply(
        bodyColor: ink,
        displayColor: ink,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        filled: true,
        fillColor: Color(0xfffbfcfa),
      ),
    ),
    home: const Studio(),
  );
}
