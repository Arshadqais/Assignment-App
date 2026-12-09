"""Create a fictitious class and two assignments through the local API."""

import argparse
from datetime import datetime, timedelta, timezone
from http.cookiejar import CookieJar
import json
from pathlib import Path
import tempfile
from urllib.request import HTTPCookieProcessor, ProxyHandler, Request, build_opener
from uuid import uuid4


def client(port):
    opener = build_opener(ProxyHandler({}), HTTPCookieProcessor(CookieJar()))

    def request(route, data=None):
        body = json.dumps(data).encode() if data is not None else None
        req = Request(f"http://127.0.0.1:{port}/api/{route}", body,
                      {"Content-Type": "application/json"})
        with opener.open(req, timeout=15) as response:
            return json.load(response)
    return request


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=3000)
    args = parser.parse_args()
    teacher, student = client(args.port), client(args.port)
    tag = uuid4().hex[:6]
    password = f"Demo!9{tag}"
    emails = {}
    for request, role in ((teacher, "teacher"), (student, "student")):
        emails[role] = f"{role[0]}{tag}@demo.com"
        request("register", {"role": role, "name": f"Demo {role.title()}",
                             "email": emails[role], "password": password})
    class_id = teacher("create-class", {"name": f"Demo {tag}", "subject": "Computing"})["id"]
    code = next(row["code"] for row in teacher("workspace")["classes"] if row["id"] == class_id)
    student("join-class", {"code": code})
    deadline = (datetime.now(timezone.utc) + timedelta(days=7)).isoformat()
    for title, kind, prompt, reference, evidence in [
        ("Written demonstration", "Written", "Explain why unit tests are useful.",
         "Unit tests detect regressions by checking expected behavior.", "detect regressions, expected behavior"),
        ("Python demonstration", "Python", "Print the numbers 1 through 3.",
         "for number in range(1, 4):\n    print(number)", "range, print"),
    ]:
        teacher("publish", {"class_id": class_id, "title": title, "kind": kind,
                            "deadline": deadline, "marking": "blocks",
                            "questions": [{"prompt": prompt, "reference": reference, "rubric": [
                                {"clo": "CLO1", "description": "Demonstrate expected behavior",
                                 "evidence": evidence, "points": 10},
                            ]}]})
    folder = Path(tempfile.mkdtemp(prefix="assignment-demo-"))
    (folder / "answer.txt").write_text("Unit tests detect regressions by checking expected behavior.", encoding="utf-8")
    (folder / "answer.py").write_text("for number in range(1, 4):\n    print(number)\n", encoding="utf-8")
    print(f"Teacher {emails['teacher']}\nStudent {emails['student']}\nFictitious demo password {password}")
    print(f"Class code {code}\nSample text and Python files {folder}")


if __name__ == "__main__":
    main()
