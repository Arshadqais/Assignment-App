# Assignment Studio

Assignment Studio is a Flutter web prototype for supervised, course-learning-outcome (CLO) assessment. Teachers publish questions, reference solutions and marking criteria. Students write answers, transcribe an image, or run Python, C++, Java, C#, or Dart. The app automatically grades submissions against the teacher reference and rubric. Teachers view read-only reports with grading findings, activity and peer similarity.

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

## Deadlines and paste activity

Deadlines are selected and displayed in the browser’s local time zone and stored in UTC. The server closes submissions when the assessment deadline passes. Older assignments with no deadline stay open.

Students can use **Paste code** in the editor. Supported browser paste events in the editor also add to the activity count. The teacher sees the recorded count and activity, and the app does not store clipboard contents separately. Paste events do not deduct marks.

## Review and reports

The teacher review queue highlights submissions with recorded code pastes in red. Open a submission for its similarity breakdown, submission timestamp, and time from first opening the assessment to submitting it. This elapsed time includes time spent away from the assessment. Older submissions without an open timestamp show unavailable time.

Both portals have a drawer for Classes, Assessment Summary, Marks, Feedback or Submission Reports, and Sign out. Assessment Summary shows publication, deadline, and submission date and time. Marks uses the released score after deductions. Choose **View details** for color-coded errors, peer overlap and recorded paste excerpts. Students see details for their own submissions, and peer names are visible only to the class teacher. Paste locations are available when a recorded sample uniquely matches the submitted code. The prototype displays scores at or above 50% in green and lower scores in red.

The Flutter frontend has 15 Dart files under `lib/`. `lib/main.dart` starts the app, and `lib/src/` contains the screens, reports, theme, and API code.

## Tab-switch deductions

While an assignment is open, the browser counts each time its page becomes hidden, including switching tabs or minimizing the window. The teacher review shows the recorded count. When the app publishes the grade, the server subtracts one mark per recorded switch from the automatic CLO total, with a minimum final score of zero. The released feedback shows the deduction and final score. The browser reports this activity, so treat it as such when reviewing the work. Counts persist in the same browser tab until submission.

## Demonstrate the workflow

1. Open **Teacher portal**, create an account, and choose **Create class** on the dashboard. Enter the class name and subject. The signed-in teacher owns the class. Open the class to copy its join code.
2. Open the class and select **New assignment or quiz**. Choose Written, Quiz (short answer), or a programming language. Enter the questions, reference, CLO criteria, and deadline date and time. Each assessment lives inside the selected class.
3. Sign out, open **Student portal**, and create a student account. Select **Join class** and enter the teacher's code. Repeat with another class code to join another class using the same account. See all joined classes with their subjects, teachers, and next deadlines on the dashboard. Open a class or switch classes using the **Class** menu.
4. Open an assignment. For written work, type an answer or upload a PNG or JPEG and correct the transcription. For coding work, enter the source, check it, and run it. Add a reflection and submit.
5. Sign back in as the teacher. In **Submission reports**, inspect the answer, automatic grade, errors, missing evidence, activity, and closest peer match.
6. Sign in as the student and open **My feedback** for the selected class to check your submission status, receipt, and released marks.
7. Submit similar answers from two accounts for the same assessment. The teacher’s **Plagiarism review** shows the highest similarity, closest peer and matching excerpts with line numbers.

## Automatic grading

Set `OPENAI_API_KEY` in the server process to use AI grading. Optionally set `OPENAI_MODEL` to an OpenAI model that supports JSON responses. The API receives the question, reference, rubric, student answer, and any code diagnostic. Keep the key server-side and use fictitious data for the demo.

The grader compares the answer with the reference and evaluates each CLO. The match percentage is the earned rubric points divided by the possible rubric points, before tab deductions. The app immediately publishes the final score and feedback. The teacher report also lists errors or missing evidence and separate same-assessment peer similarity signals.

If AI is unavailable, the app labels the result as a fallback and scores it using reference term coverage and rubric phrase matches. This fallback checks wording and tokens, so paraphrases and alternative implementations may score differently. Previously submitted results keep their original release status.

This single-machine demo stores accounts, class memberships, assignments, and feedback locally in `.assignment-data/`. Demo records created before classroom accounts stay in that file and are outside the class-scoped portals. Use fictitious data and keep the server on loopback. English OCR accuracy varies with handwriting and photo quality. Code runs in restricted containers. Compiler diagnostics appear in the assignment workspace. Automated unit-test grading, document-level mistake annotations and external plagiarism search remain future work.
