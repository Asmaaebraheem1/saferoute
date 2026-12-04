# 01 — Installation

Everything here is **Windows `cmd`** syntax.

## Prerequisites

| Tool | Version | Check |
|---|---|---|
| Python | 3.15 | `python --version` |
| Flutter | stable | `flutter --version` |
| Git | any recent | `git --version` |
| GitHub CLI | any recent | `gh --version` |

## Backend

```cmd
cd backend
py -3.15 -m venv .venv
.venv\Scripts\activate
python -m pip install --upgrade pip
pip install -r requirements.txt -r requirements-dev.txt
copy .env.example .env
python -m flask --app run.py db upgrade
python -m flask --app run.py seed
python run.py
```

- API: `http://127.0.0.1:5000/api/v1/health`
- Swagger: `http://127.0.0.1:5000/api/`
- Admin: `http://127.0.0.1:5000/admin/login`

## Mobile

The repo ships `lib/` + `test/` only — the platform folders (`android/`, `ios/`) are generated once so
they match your local Flutter version (this is also what regenerates `local.properties`, Gradle
wrappers and the Xcode project):

```cmd
cd mobile
flutter create --platforms=android,ios --project-name saferoute .
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5000/api/v1
```

`flutter create .` never overwrites `lib/`, `test/` or `pubspec.yaml`; it only fills in the missing
platform folders. Run it once, commit the result, then everyone else just runs `flutter pub get`.

Android emulator reaches the host through `10.0.2.2`.
Physical phone: start the backend with `HOST=0.0.0.0`, then use the PC LAN IP.

## Tests

```cmd
cd backend
.venv\Scripts\activate
python -m pytest --cov=app --cov-report=term-missing --cov-fail-under=50
```

```cmd
cd mobile
flutter analyze
flutter test --coverage
```

## Troubleshooting

| Symptom | Fix |
|---|---|
| `ModuleNotFoundError: app` | run from `backend/` |
| `instance/instance/...` DB path | check `DATABASE_URL` resolution |
| Emulator cannot reach backend | `10.0.2.2`, `HOST=0.0.0.0` |
| Arabic text overflows | RTL layout check + shorter ARB strings |

Related: #2, #3
