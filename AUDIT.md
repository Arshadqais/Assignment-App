# Assignment Studio audit

| Severity | Area | Finding | Proposed repair |
| --- | --- | --- | --- |
| High | Attachment import · `server.py`, `api.dart`, both authoring forms | Imports append automatically, discard original files, and cap uploads at 5 MiB. Scanned PDFs have no OCR path. | Bound uploads, validate content, offer explicit edit choices, and associate stored files with authorized owners and records. |
| High | Grading · `server.py` | Token coverage can reward prompt copying and penalize paraphrases. Immediate release bypasses instructor review. | Use stable rubric criteria, validated semantic grading, cautious provisional fallback, and teacher approval. |
| High | Submissions · `server.py`, `submission_form.dart` | Grading precedes persistence. Repeated requests can create multiple submissions. Drafts are held in memory. | Persist first, ensure idempotency, authorize resubmissions and recover drafts and incomplete grading. |
| High | Persistence · `server.py` | JSON storage has no database constraints or grading revision history. | Migrate transactionally with a recoverable backup. |
| Medium | Authentication · `auth_form.dart`, `server.py` | Registration blocks academic domains and addresses over 20 characters. | The latest registration requirements accept academic domains and addresses up to 254 characters. Existing accounts can still sign in. |
| Medium | Authoring · `publish_form.dart`, `server.py` | Multiple publishing modes and a single criterion per question block complicate CLO authoring. There are no saved drafts. | Use one question editor and editable criterion lists with stable identifiers. |
| Medium | Reports · `review_form.dart`, `server.py` | Tab switches affect marks and pastes are highlighted as flags. | Use advisory activity and similarity indicators. |
| Medium | API · `api.dart`, `server.py` | HTML and malformed responses surface decoding errors. Requests lack a frontend timeout or dependency status endpoint. | Bound request duration and provide actionable errors and dependency checks. |
| Medium | Runners · `server.py`, `submission_form.dart` | Runtime dependency failures are discovered during execution. | Report image availability before execution and retain existing container isolation. |
| Medium | Demo and testing · `README.md` | No automated suite or repeatable sample data. The documented immediate grade release reflects the existing implementation. | Add regression coverage, demo data and setup instructions, and update the guide as behaviors change. |

## Changes verified against the audit

The import regression suite exercises original content validation, normal and scanned PDFs, DOCX tables, OCR, source indentation, and malformed attachments. The class workflow exercises separate account roles, teacher-only grading, original-file authorization, receipt retries, late-submission rejection, and resubmission history.

The basic grading workflow is suitable for a demonstration in which the teacher reviews every estimate. The deterministic checks only measure limited evidence and can still miss valid alternatives or complex contradictions. The live provider path needs a representative, teacher-scored evaluation set before making accuracy claims.

SQLite separates core records and preserves legacy payloads, including orphaned links and duplicate historical submissions. Further normalization of nested rubric and grade data, shared teacher drafts, unified paper/question authoring, and stale attachment cleanup remain separate follow-up areas. Platform-specific OCR behavior still needs validation outside Linux.

## Sign-in and assessment update

Direct sign-in, academic email validation, and live name and password checklists address the first-login and registration requirements. Publishing enforces the 20-mark cap. Numbered coding papers now render one workspace per main question, and connected marked subparts stay in the parent's rubric. New provisional coding marks can reflect retained browser paste evidence, with teacher override. Active tab-switch monitoring and coding reflection were removed.

The broader specification still calls for a structured visual question importer, full theory OCR workflows, execution-error and teacher-approved similarity deductions, fractional marks, further dashboard simplification, and expanded demonstration fixtures. The named Advanced Programming DOCX was not included with the pasted requirements. The suite uses a generated DOCX with the described parts.
