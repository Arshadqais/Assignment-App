import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderEditable;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

import 'src/import_choice.dart';

part 'src/api.dart';
part 'src/theme.dart';
part 'src/studio.dart';
part 'src/instructions.dart';
part 'src/assessment_tile.dart';
part 'src/status_pill.dart';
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
part 'src/marks_card.dart';
part 'src/marks_details.dart';
part 'src/answer_feedback.dart';
part 'src/findings_section.dart';
part 'src/annotated_answer.dart';
part 'src/assignment_app.dart';
part 'src/code_completion.dart';
part 'src/peer_comparison.dart';

void main() => runApp(const AssignmentApp());
