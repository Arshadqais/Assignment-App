# Assignment Studio

Assignment Studio is a Flutter web prototype for supervised, course-learning-outcome (CLO) assessment. Teachers publish questions, reference solutions and marking criteria. Students write answers, transcribe an image, or run Python, C++, Java, C#, or Dart. Teachers review draft grades, student reflections, activity events and peer similarity before releasing feedback.

## Run from a VS Code terminal

Install Flutter 3.38.9 (Dart 3.10), Python 3.10+, and Tesseract with English language data. Code execution and compiled-language checks also require Docker. Open this folder in VS Code and run the following commands in its terminal.

```sh
flutter pub get --enforce-lockfile
flutter analyze
flutter build web --no-web-resources-cdn
python3 server.py
```

Open `http://127.0.0.1:8080`. On Windows, use `py -3 server.py` if `python3` is unavailable. Rebuild Flutter after UI changes and refresh the browser. On Linux, you can also build with Docker.

```sh
docker run --rm -v "$PWD:/app" -w /app instrumentisto/flutter:3.38.9 \
  bash -lc 'flutter pub get --enforce-lockfile && flutter analyze && flutter build web --no-web-resources-cdn'
```

## Enable code runners

Start Docker Desktop on macOS or your local Docker daemon on Linux. From the project folder, prepare the languages you plan to run:

```sh
docker pull python:3.12-alpine
docker pull gcc:14
docker pull eclipse-temurin:21-jdk
docker build -t assignment-studio-dotnet:8.0 runners/dotnet
docker pull dart:stable
```

Use standalone programs with standard libraries. Java submissions use `Main.java` and a `Main` class. C# supports a single `Program.cs` on .NET 8. Programs run without network access or interactive input. Python syntax checking also works without Docker.

## Tab-switch deductions

While an assignment is open, the browser counts each time its page becomes hidden, including switching tabs or minimizing the window. The teacher review shows the recorded count. When the teacher releases feedback, the server subtracts one mark per recorded switch from the approved CLO total, with a minimum final score of zero. The released feedback shows the deduction and final score. The browser reports this activity, so treat it as such when reviewing the work. Counts persist in the same browser tab until submission.

## Demonstrate the workflow

1. Open **Teacher portal**, create an account, and choose **Create class** on the dashboard. Enter the class name, subject, and deadline. Open the class to copy its join code.
2. In **Teacher → Create assignment**, choose Written or a programming language, enter a question and reference, and add CLO criteria with points and evidence phrases. Assignments are published to the selected class.
3. Sign out, open **Student portal**, and create a student account. Select **Join class** and enter the teacher's code. Repeat with another class code to join another class using the same account. See all joined classes with their subjects, teachers, and deadlines on the dashboard. Open a class or switch classes using the **Class** menu.
4. Open an assignment. For written work, type an answer or upload a PNG or JPEG and correct the transcription. For coding work, enter the source, check it, and run it. Add a reflection and submit.
5. Sign back in as the teacher. In **Review queue**, inspect the answer, activity and draft. Adjust marks and feedback, then release the result.
6. Sign in as the student and open **My feedback** for the selected class to check your submission status, receipt, and released marks.
7. Submit an answer from a second student account in the same class to demonstrate same-assignment phrase similarity.

## Grading agent

Set `OPENAI_API_KEY` in the server process to enable model-assisted drafts. Optionally set `OPENAI_MODEL` to choose a model that supports JSON responses. The configured API receives the question, answer, rubric, reference solution and student reflection. Configure it before using any real student data. The server keeps the key out of the browser. Without a working API, the app labels its rubric phrase-matching draft.

This single-machine demo stores accounts, class memberships, assignments, and feedback locally in `.assignment-data/`. Demo records created before classroom accounts stay in that file and are outside the class-scoped portals. Use fictitious data and keep the server on loopback. English OCR accuracy varies with handwriting and photo quality. Code runs in restricted containers. Compiler diagnostics appear in the assignment workspace. Automated unit-test grading, document-level mistake annotations and external plagiarism search remain future work.
