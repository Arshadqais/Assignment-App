import base64
from contextlib import contextmanager
from datetime import datetime, timedelta, timezone
from functools import partial
from http.cookiejar import CookieJar
import io
import json
from pathlib import Path
import shutil
import tempfile
import threading
import unittest
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.request import HTTPCookieProcessor, ProxyHandler, Request, build_opener
from zipfile import ZipFile

import server
import storage


def attachment(filename, contents):
    return {"filename": filename, "file": base64.b64encode(contents).decode()}


def text_pdf():
    stream = b"BT /F1 22 Tf 30 90 Td (Assignment Studio) Tj ET"
    objects = [
        b"<< /Type /Catalog /Pages 2 0 R >>",
        b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
        b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 300 140] "
        b"/Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>",
        b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
        f"<< /Length {len(stream)} >>\nstream\n".encode() + stream + b"\nendstream",
    ]
    data = b"%PDF-1.4\n"
    positions = []
    for index, obj in enumerate(objects, 1):
        positions.append(len(data))
        data += f"{index} 0 obj\n".encode() + obj + b"\nendobj\n"
    xref = len(data)
    data += b"xref\n0 6\n0000000000 65535 f \n"
    data += b"".join(f"{position:010d} 00000 n \n".encode() for position in positions)
    return data + f"trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n{xref}\n%%EOF\n".encode()


class ImportTests(unittest.TestCase):
    def test_indentation(self):
        self.assertEqual(server.read_paper(attachment("example.py", b"if True:\n    pass\n")),
                         "if True:\n    pass")

    def test_invalid_files(self):
        for filename, payload in [
            ("empty.txt", b""), ("binary.txt", b"test\0data"), ("old.doc", b"text"),
            ("broken.docx", b"zip"), ("mislabeled.jpg", b"\x89PNG\r\n\x1a\n"),
            ("broken.pdf", b"pdf"), ("blank.txt", b"  "),
        ]:
            with self.subTest(filename=filename), self.assertRaises(ValueError):
                server.read_paper(attachment(filename, payload))

    def test_size_limit(self):
        with patch.object(server, "MAX_UPLOAD", 4), self.assertRaises(ValueError):
            server.read_paper(attachment("large.txt", b"12345"))

    def test_docx_table(self):
        document = io.BytesIO()
        with ZipFile(document, "w") as archive:
            archive.writestr("word/document.xml", """
                <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
                <w:body><w:tbl><w:tr><w:tc><w:p><w:r><w:t>Table content</w:t></w:r>
                </w:p></w:tc></w:tr></w:tbl></w:body></w:document>""")
        self.assertEqual(server.read_paper(attachment("table.docx", document.getvalue())), "Table content")

    @unittest.skipUnless(shutil.which("pdftotext"), "Poppler is unavailable")
    def test_text_pdf(self):
        self.assertIn("Assignment Studio", server.read_paper(attachment("paper.pdf", text_pdf())))

    @unittest.skipUnless(all(shutil.which(tool) for tool in ("tesseract", "pdftotext", "pdftoppm", "pdfinfo")),
                         "Tesseract or Poppler is unavailable")
    def test_image_and_scanned_pdf(self):
        try:
            from PIL import Image, ImageDraw, ImageFont
        except ImportError:
            self.skipTest("Pillow fixture generator is unavailable")
        try:
            font = ImageFont.truetype("DejaVuSans.ttf", 64)
        except OSError:
            self.skipTest("DejaVu Sans fixture font is unavailable")
        image = Image.new("RGB", (1000, 250), "white")
        ImageDraw.Draw(image).text((50, 70), "Assignment Studio", fill="black", font=font)
        for fmt, name in (("PNG", "scan.png"), ("PDF", "scan.pdf")):
            with self.subTest(fmt=fmt):
                output = io.BytesIO()
                image.save(output, format=fmt)
                self.assertIn("Assignment Studio", server.read_paper(attachment(name, output.getvalue())))


class PaperWorkspaceTests(unittest.TestCase):
    def test_numbered_questions_generate_independent_workspaces(self):
        for count in (1, 3, 5, 10):
            with self.subTest(count=count):
                paper = "\n".join(f"Question {index}: Print a message (2 marks)"
                                  for index in range(1, count + 1))
                fields = server.assessment_questions({"prompt": paper, "marking": "paper"}, "Python")
                self.assertTrue(fields["question_blocks"])
                self.assertEqual(len(fields["questions"]), count)
                self.assertEqual(sum(row["points"] for row in fields["rubric"]), 2 * count)

    def test_connected_parts_share_one_workspace_per_question(self):
        paper = """Total Marks: 20
Question No. 1: Object-Oriented Programming (10 marks)
Part (a): Base class, 4 marks.
Part (b): Inheritance and method overriding, 4 marks.
Part (c): Demonstration, 2 marks.
Q.2: File Handling and Exception Handling (10 marks)
Part (a): File reading, 3 marks.
Part (b): Exception handling, 4 marks.
Part (c): Data processing, 3 marks."""
        from xml.sax.saxutils import escape

        paragraphs = "".join(f"<w:p><w:r><w:t>{escape(line)}</w:t></w:r></w:p>" for line in paper.splitlines())
        document = io.BytesIO()
        with ZipFile(document, "w") as archive:
            archive.writestr("word/document.xml",
                             '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
                             f"<w:body>{paragraphs}</w:body></w:document>")
        extracted = server.read_paper(attachment("advanced-programming-fixture.docx", document.getvalue()))
        fields = server.assessment_questions({"prompt": extracted, "marking": "paper"}, "Python")
        self.assertTrue(fields["question_blocks"])
        self.assertEqual([[row["points"] for row in q["rubric"]] for q in fields["questions"]],
                         [[4, 4, 2], [3, 4, 3]])


class GradingTests(unittest.TestCase):
    assignment = {"prompt": "Explain evaporation in the water cycle.", "reference": "Water becomes vapor.",
                  "kind": "Written", "rubric": [{"clo": "CLO1", "points": 10, "evidence": "becomes vapor"}]}

    def test_provisional_outcomes(self):
        examples = {
            "": 0,
            "Explain evaporation in the water cycle.": 0,
            "Paris is in France.": 0,
            "Water becomes vapor.": 5,
            "Water never becomes vapor.": 0,
        }
        with patch.dict(server.os.environ, {"OPENAI_API_KEY": ""}):
            for answer, score in examples.items():
                with self.subTest(answer=answer):
                    grade = server.auto_grade(self.assignment, {"answer": answer})
                    self.assertEqual(grade["scores"], [score])
                    self.assertEqual(server.release_grade(grade, self.assignment, answer)["final_score"], score)

    def test_only_coding_question_with_retained_paste_is_zeroed(self):
        question = {"rubric": [{"clo": "CLO1", "points": 10}]}
        assignment = {"kind": "Python", "questions": [question, question]}
        evidence = {"line": 1, "end_line": 1, "excerpt": "print(1)"}
        submission = {"questions": [{"paste_locations": []}, {"paste_locations": [evidence]}]}
        grade = {"scores": [8, 9], "findings": [],
                 "questions": [{"scores": [8], "findings": []}, {"scores": [9], "findings": []}]}
        with patch.dict(server.os.environ, {"ASSIGNMENT_ZERO_PASTED_CODE": "1"}):
            server.apply_coding_paste_policy(assignment, submission, grade)
        self.assertEqual(grade["scores"], [8, 0])
        self.assertEqual(grade["paste_penalties"][0]["deduction"], 9)
        self.assertEqual(grade["paste_penalties"][0]["question"], 2)


    def test_structured_semantic_response_and_invalid_marks(self):
        answer = "Liquid water changes into a gas."
        expected = self.assignment | {"rubric": [self.assignment["rubric"][0] | {"id": "clo-1"}]}
        criterion = {
            "id": "clo-1", "maximum": 10, "awarded": 10, "explanation": "Correct change of state.",
            "missing_concepts": [], "evidence": [answer],
        }
        for awarded in (10, 30):
            with self.subTest(awarded=awarded):
                result = {"criteria": [criterion | {"awarded": awarded}],
                          "feedback": "The change of state is correct.", "findings": []}
                body = {"choices": [{"message": {"content": json.dumps(result)}}]}
                with patch.dict(server.os.environ, {"OPENAI_API_KEY": "test-key"}), patch.object(
                    server.urllib.request, "urlopen", return_value=io.BytesIO(json.dumps(body).encode())
                ):
                    grade = server.auto_grade(expected, {"answer": answer})
                self.assertEqual(grade["scores"], [10] if awarded == 10 else [0])


    def test_ai_error_preserves_provisional_estimate(self):
        with patch.dict(server.os.environ, {"OPENAI_API_KEY": "test-key"}), patch.object(
            server, "agent_review", side_effect=OSError
        ):
            grade = server.auto_grade(self.assignment, {"answer": "Water becomes vapor."})
        self.assertEqual(grade["scores"], [5])
        self.assertIn("AI unavailable", grade["source"])


@contextmanager
def running_server(data_path):
    with patch.object(server, "DATA", data_path), patch.dict(server.os.environ, {"OPENAI_API_KEY": ""}):
        with server.ThreadingHTTPServer(("127.0.0.1", 0), partial(server.Handler, directory="build/web")) as httpd:
            thread = threading.Thread(target=httpd.serve_forever, daemon=True)
            thread.start()
            try:
                yield f"http://127.0.0.1:{httpd.server_port}/api/"
            finally:
                httpd.shutdown()
                thread.join()


def client(base):
    opener = build_opener(ProxyHandler({}), HTTPCookieProcessor(CookieJar()))

    def request(route, data=None, expected=200):
        body = json.dumps(data).encode() if data is not None else None
        req = Request(base + route, body, {"Content-Type": "application/json"})
        try:
            response = opener.open(req, timeout=10)
        except HTTPError as error:
            response = error
        with response:
            result = json.load(response)
            if response.code != expected:
                raise AssertionError((route, response.code, result))
            return result
    return request


class RunnerTests(unittest.TestCase):
    def test_python_syntax(self):
        self.assertIsNone(server.run_code("Python", "print(1)", check=True)["diagnostic"])
        self.assertIn("Line 1", server.run_code("Python", "print(", check=True)["diagnostic"])

    def test_python_container_output_and_timeout(self):
        if not server.docker_available("image", "inspect", server.RUNNERS["Python"][0]):
            self.skipTest("Python runner image or Docker daemon unavailable")
        self.assertEqual(server.run_code("Python", 'print("runner ready")'),
                         {"output": "runner ready", "ok": True})
        result = server.run_code("Python", "import time\ntime.sleep(30)")
        self.assertFalse(result["ok"])
        self.assertIn("time limit", result["output"])


class StorageTests(unittest.TestCase):
    def test_migration_keeps_legacy_records_and_backup(self):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / "store.json"
            legacy = {
                "users": [{"id": "student"}],
                "assignments": [{"id": "assignment", "class_id": "missing-legacy-class"}],
                "submissions": [
                    {"id": "first", "student_id": "student", "assignment": "assignment"},
                    {"id": "second", "student_id": "student", "assignment": "assignment"},
                ],
                "legacy_metadata": {"sample": True},
            }
            source.write_text(json.dumps(legacy))
            database, backup = storage.migrate(source)
            self.assertEqual(backup.read_bytes(), source.read_bytes())
            extracted = storage.read(database)
            for key, value in legacy.items():
                self.assertEqual(extracted[key], value)
            with self.assertRaises(FileExistsError):
                storage.migrate(source)


class WorkflowTests(unittest.TestCase):
    def test_registration_field_rules(self):
        with tempfile.TemporaryDirectory() as directory, running_server(Path(directory) / "store.json") as base:
            submit = client(base)
            valid = {"role": "student", "name": "Demo Student",
                     "email": "student.registration@example.edu.pk", "password": "DemoExample!9"}
            for field, value in (
                ("name", " Demo"), ("name", "Demo9"), ("name", "De"), ("name", "A" * 31),
                ("email", " example@gmail.com"), ("email", "examplegmail.com"),
                ("email", "example@-gmail.org"), ("email", "x" * 250 + "@gmail.com"),
                ("password", " DemoExample!9"), ("password", "demoexample!9"),
                ("password", "DemoExample!!"), ("password", "DemoExample99"),
            ):
                with self.subTest(field=field, value=value):
                    submit("register", valid | {field: value}, 400)
            self.assertEqual(submit("register", valid)["user"]["name"], valid["name"])


    def test_publish_caps_total_marks(self):
        with tempfile.TemporaryDirectory() as directory, running_server(Path(directory) / "store.json") as base:
            teacher = client(base)
            teacher("register", {"name": "Demo Teacher", "role": "teacher",
                                 "email": "teacher@university.edu.pk", "password": "DemoExample!9"})
            room = teacher("create-class", {"name": "Demo", "subject": "Science"})["id"]
            payload = {"class_id": room, "title": "Paper", "kind": "Python", "marking": "paper",
                       "deadline": (datetime.now(timezone.utc) + timedelta(days=1)).isoformat()}
            teacher("publish", payload | {"prompt": "Question 1: Print a message (21 marks)"}, 400)
            teacher("publish", payload | {"prompt": "Question 1: Print a message (20 marks)"})
            self.assertEqual(len(teacher("workspace")["assignments"]), 1)

    def test_late_and_authorized_resubmission(self):
        with tempfile.TemporaryDirectory() as directory, running_server(Path(directory) / "store.json") as base:
            teacher, student = client(base), client(base)
            for actor, role in ((teacher, "teacher"), (student, "student")):
                actor("register", {"name": f"Demo {role.title()}", "role": role,
                                   "email": f"{role}@demo.com", "password": "DemoExample!9"})
            room_id = teacher("create-class", {"name": "Demo", "subject": "Science"})["id"]
            student("join-class", {"code": teacher("workspace")["classes"][0]["code"]})
            deadline = datetime.now(timezone.utc) + timedelta(days=1)
            teacher("publish", {
                "class_id": room_id, "title": "Water", "kind": "Written", "marking": "blocks",
                "deadline": deadline.isoformat(),
                "questions": [{"prompt": "Explain evaporation.", "points": 10}],
            })
            row = student("workspace")["assignments"][0]
            first = {"assignment": row["id"], "answers": [{"answer": "Water changes state."}]}
            second = first | {"answers": [{"answer": "Liquid water turns into vapor."}]}
            prior = student("submit", first)["receipt"]
            student("submit", second, 400)
            teacher("allow-resubmission", {"submission": prior})
            self.assertTrue(student("workspace")["submissions"][0]["resubmission_allowed"])
            with server.LOCK:
                state = server.read_store()
                state["assignments"][0]["deadline"] = (deadline - timedelta(days=2)).isoformat()
                server.save_store(state)
            student("submit", second, 400)
            self.assertEqual(student("submit", first)["receipt"], prior)
            teacher("extend-deadline", {"assignment": row["id"], "deadline": deadline.isoformat()})
            new = student("submit", second)["receipt"]
            self.assertNotEqual(prior, new)
            records = teacher("workspace")["submissions"]
            self.assertEqual(len(records), 1)
            self.assertEqual(records[0]["submission_revisions"][0]["id"], prior)


    def test_class_submission_release_and_restart(self):
        with tempfile.TemporaryDirectory() as directory:
            store = Path(directory) / "store.json"
            with running_server(store) as base:
                teacher = client(base)
                student = client(base)
                outsider = client(base)
                self.assertEqual(teacher("health")["max_upload_bytes"], server.MAX_UPLOAD)
                for actor, role, name in (
                    (teacher, "teacher", "Teacher"),
                    (student, "student", "Student"),
                    (outsider, "student", "Outsider"),
                ):
                    actor("register", {"role": role, "email": f"{name}@demo.com",
                                       "name": name, "password": "DemoExample!9"})
                classroom = teacher("create-class", {"name": "Demo", "subject": "Science"})["id"]
                code = teacher("workspace")["classes"][0]["code"]
                student("join-class", {"code": "INVALID"}, 400)
                for _ in range(2):
                    self.assertEqual(student("join-class", {"code": code})["id"], classroom)
                self.assertEqual(len(server.read_store()["memberships"]), 1)
                deadline = datetime.now(timezone.utc) + timedelta(days=1)
                teacher("publish", {"class_id": classroom, "title": "Water", "kind": "Written",
                                    "marking": "blocks", "deadline": deadline.isoformat(),
                                    "questions": [{"prompt": "Explain evaporation.",
                                                   "reference": "Water becomes vapor.", "points": 10}]})
                row = student("workspace")["assignments"][0]
                self.assertNotIn("reference", row)
                data = attachment("answer.txt", b"Water becomes vapor.")
                imported = student("answer-text", data | {"assignment": row["id"], "save": True})
                file_id = imported["attachment"]["id"]
                outsider(f"attachments/{file_id}", expected=404)
                teacher(f"attachments/{file_id}", expected=404)
                submission = {"assignment": row["id"], "answers": [{"answer": "Water becomes vapor."}],
                              "attachments": [file_id]}
                outsider("submit", submission, 403)
                receipt = student("submit", submission)["receipt"]
                self.assertEqual(student("submit", submission)["receipt"], receipt)
                student("submit", submission | {"answers": [{"answer": "Changed"}]}, 400)
                owner_report = teacher("workspace")["submissions"][0]
                self.assertEqual(owner_report["attachments"][0]["id"], file_id)
                self.assertEqual(server.attachment_path(file_id).read_bytes(), b"Water becomes vapor.")
                outsider(f"attachments/{file_id}", expected=404)
                student("remove-attachment", {"id": file_id}, 403)
                pending = student("workspace")["submissions"][0]
                self.assertIsNone(pending["released"])
                self.assertNotIn("draft", pending)
                student(f"mark-details/{receipt}", expected=404)
                approval = {"submission": receipt, "scores": [8], "feedback": "Explain the heat source."}
                student("release-grade", approval, 403)
                teacher("release-grade", approval | {"scores": [11]}, 400)
                teacher("release-grade", approval)
                teacher("regrade", {"submission": receipt})
                teacher("extend-deadline", {"assignment": row["id"],
                                             "deadline": (deadline + timedelta(days=1)).isoformat()})
                student("extend-deadline", {"assignment": row["id"],
                                             "deadline": (deadline + timedelta(days=2)).isoformat()}, 403)
                self.assertEqual(student("workspace")["submissions"][0]["released"]["final_score"], 8)
                self.assertEqual(len(teacher("workspace")["submissions"]), 1)
                student("logout", {})
                self.assertIsNone(student("session")["user"])
            with running_server(store) as base:
                student = client(base)
                student("login", {"role": "student", "email": "student@demo.com",
                                  "password": "DemoExample!9"})
                self.assertEqual(student("workspace")["submissions"][0]["released"]["final_score"], 8)


if __name__ == "__main__":
    unittest.main()
