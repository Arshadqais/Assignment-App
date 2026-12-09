"""Optional Chromium demo smoke test. Run after building the Flutter web app."""

from datetime import datetime, timedelta, timezone
import os
from pathlib import Path
from tempfile import TemporaryDirectory

from playwright.sync_api import expect, sync_playwright

from test_server import client, running_server


PASSWORD = "DemoExample!9"


def sign_in(page, origin, role):
    response = page.request.post(origin + "/api/login", data={
        "role": role, "email": f"{role}@demo.com", "password": PASSWORD,
    })
    assert response.ok, response.text()
    page.goto(origin)
    page.locator("flt-semantics-placeholder").dispatch_event("click")
    expect(page.get_by_role("heading", name=f"{role.title()} dashboard")).to_be_visible()


def run():
    with TemporaryDirectory() as directory, running_server(Path(directory) / "store.json") as base:
        teacher = client(base)
        student = client(base)
        for actor, role in ((teacher, "teacher"), (student, "student")):
            actor("register", {"name": f"Demo {role.title()}", "role": role,
                               "email": f"{role}@demo.com", "password": PASSWORD})
        room = teacher("create-class", {"name": "Demo Science", "subject": "Science"})["id"]
        student("join-class", {"code": teacher("workspace")["classes"][0]["code"]})
        teacher("publish", {
            "class_id": room, "title": "Water cycle", "kind": "Written",
            "marking": "blocks", "deadline": (datetime.now(timezone.utc) + timedelta(days=1)).isoformat(),
            "questions": [{"prompt": "Explain evaporation.", "reference": "Water becomes vapor.",
                           "rubric": [{"clo": "CLO1", "description": "Describe the change of state",
                                       "evidence": "becomes vapor", "points": 10}]}],
        })
        teacher("publish", {
            "class_id": room, "title": "Python exercise", "kind": "Python",
            "marking": "paper", "deadline": (datetime.now(timezone.utc) + timedelta(days=1)).isoformat(),
            "prompt": "Question 1: Print a message (5 marks)\nQuestion 2: Print two messages (5 marks)",
        })
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(
                executable_path=os.getenv("CHROMIUM_PATH", "/usr/bin/chromium"),
            )
            origin = base.removesuffix("/api/")
            guest = browser.new_page()
            guest.goto(origin)
            guest.locator("flt-semantics-placeholder").dispatch_event("click")
            expect(guest.get_by_role("textbox", name="Email address")).to_be_visible()
            expect(guest.get_by_role("textbox", name="Password")).to_be_visible()
            expect(guest.get_by_role("button", name="Sign in", exact=True)).to_be_visible()
            guest.close()
            learner = browser.new_page(viewport={"width": 1400, "height": 1000})
            learner.set_default_timeout(12000)
            sign_in(learner, origin, "student")
            learner.get_by_role("button", name="Assignments", exact=False).last.click()
            learner.get_by_role("button", name="Python exercise", exact=False).last.click()
            expect(learner.get_by_role("button", name="Check code")).to_have_count(2)
            expect(learner.get_by_role("button", name="Run Python")).to_have_count(2)
            expect(learner.get_by_role("textbox", name="Reflection (optional)")).to_have_count(0)
            for label in ("Attach answer file", "Paste code", "Record revision"):
                expect(learner.get_by_role("button", name=label)).to_have_count(0)
            learner.reload()
            learner.locator("flt-semantics-placeholder").dispatch_event("click")
            learner.get_by_role("button", name="Assignments", exact=False).last.click()
            learner.get_by_role("button", name="Water cycle", exact=False).last.click()
            answer = learner.get_by_role("textbox", name="Written answer")
            expect(answer).to_be_visible()
            for label in ("Attach answer file", "Paste code", "Record revision"):
                expect(learner.get_by_role("button", name=label)).to_have_count(0)
            answer.fill("Water becomes vapor.")
            expect(answer).to_have_value("Water becomes vapor.")
            learner.reload()
            learner.locator("flt-semantics-placeholder").dispatch_event("click")
            learner.get_by_role("button", name="Assignments", exact=False).last.click()
            learner.get_by_role("button", name="Water cycle", exact=False).last.click()
            answer.click()
            expect(answer).to_have_value("Water becomes vapor.")
            learner.get_by_role("button", name="Submit assignment").click()
            expect(learner.get_by_role("alertdialog")).to_contain_text("Assignment submitted")
            learner.get_by_role("button", name="Done", exact=True).click()
            result = student("workspace")["submissions"][0]
            assert result["released"] is None

            instructor = browser.new_page(viewport={"width": 1400, "height": 1000})
            instructor.set_default_timeout(12000)
            sign_in(instructor, origin, "teacher")
            instructor.get_by_role("button", name="Create Tab", exact=False).last.click()
            title = instructor.get_by_role("textbox", name="Assignment title")
            title.fill("Saved draft example")
            instructor.get_by_role("button", name="Save draft", exact=True).click()
            expect(instructor.get_by_role("button", name="Update saved draft")).to_be_visible()
            instructor.reload()
            instructor.locator("flt-semantics-placeholder").dispatch_event("click")
            instructor.get_by_role("button", name="Create Tab", exact=False).last.click()
            restored = instructor.get_by_role("textbox", name="Assignment title")
            restored.click()
            expect(restored).to_have_value("Saved draft example")
            instructor.get_by_role("button", name="Reports Tab", exact=False).last.click()
            instructor.get_by_role("button", name="Water cycle", exact=False).last.click()
            instructor.get_by_role("button", name="Review and release").click()
            instructor.get_by_role("textbox", name="Q1 · CLO1 (0–10)").fill("8")
            instructor.get_by_role("textbox", name="Teacher feedback").click()
            instructor.keyboard.type("Explain how heat drives the change.")
            instructor.get_by_role("button", name="Release", exact=True).click()
            expect(instructor.get_by_role("button", name="Revise released grade")).to_be_visible()
            assert student("workspace")["submissions"][0]["released"]["final_score"] == 8
            browser.close()
            print("Chromium verified student draft recovery and receipt, then teacher correction and release.")


if __name__ == "__main__":
    run()
