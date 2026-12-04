# Demo — SafeRoute

## Before you start

| Item | Value |
|---|---|
| Backend | `http://127.0.0.1:5000` |
| API health | `http://127.0.0.1:5000/api/v1/health` |
| Swagger | `http://127.0.0.1:5000/api/` |
| Admin | `http://127.0.0.1:5000/admin/login` |
| Admin login | `admin@saferoute.app` / `Admin12345` |
| Demo driver (Arabic) | `driver@saferoute.app` / `Driver12345` |
| Second driver (Arabic) | `ahmed@saferoute.app` / `Driver12345` |
| Third driver (English) | `lucy@saferoute.app` / `Driver12345` |
| Mobile | Android emulator → `http://10.0.2.2:5000/api/v1` |
| Reset | `python -m flask --app run.py seed --reset` |

## 10-minute path

| # | Step | Expected |
|---|---|---|
| 1 | `GET /api/v1/health` in a browser | `status: ok`, `db: ok`, `model.loaded: true` |
| 2 | Open `/admin/`, log in | dashboard with KPI cards and the active model version |
| 3 | Admin → Collisions, filter year 2025 | seeded rows, KSI column |
| 4 | Admin → Model insights | version, recall/precision/F1, threshold, top feature weights |
| 5 | Open the app (emulator) | Splash → Welcome → Home map with coloured cells |
| 6 | Switch language in Settings | whole app flips to Arabic + RTL |
| 7 | Home → tap a red cell | Place details: risk index, worst hour, victims, advice |
| 8 | "Check a trip" → place, 18:00, car, rain | Result: band + KSI % + 3 reasons + one tip |
| 9 | Result → "Best time to leave" | hour list with the safest hour first |
| 10 | Safest route → two routes → choose | risk per route, share sheet |
| 11 | Drive mode → simulate approach | "dangerous spot ahead" alert, SOS button |
| 12 | End trip | Trip summary + alert history |
| 13 | Back to admin → Predictions | the app's predictions with bands and model version |
| 14 | `/api/v1/ai/explain` (Swagger) | text, or `fallback: true` when no key is configured |

## Fallbacks

- **AI down / 429 / no key:** the app shows the template sentence, `fallback: true`; no error dialog.
- **Model artifact missing:** `/predict` answers from the rules fallback and the app shows the
  "model is being updated" note; `/health` reports `model.loaded: false`.
- **Empty DB:** `seed --reset`, then retry.
- **Offline mobile:** cached areas/hotspots + offline banner on Home.
- **Emulator cannot reach backend:** check `10.0.2.2` and `HOST=0.0.0.0`.
- **Arabic layout issue:** switch to EN, show the same screen, note the fix in the issue.

## Reset after the demo

```cmd
cd backend
.venv\Scripts\activate
python -m flask --app run.py seed --reset
```
