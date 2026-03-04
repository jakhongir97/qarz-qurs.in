# Qarz-Qurs iOS App

This folder contains the source code and Xcode project for the Qarz-Qurs iOS Application.

## Getting Started

I have generated the Xcode project file for you. You do not need to create a project manually.

1.  **Open the Project**:
    *   Navigate to this repository folder in Finder.
    *   Double-click **`Qarz-Qurs.xcodeproj`** to open it in Xcode.

2.  **Run the App**:
    *   In Xcode, select a Simulator (e.g., iPhone 15 or 16) from the top toolbar.
    *   Click the **Play** button (or press `Cmd + R`) to build and run.

## Configuration

*   **API URL**: Configured through build settings (`API_BASE_URL`) in `project.yml`.
*   **Legacy Apple Pay Endpoint Flag**: `USE_LEGACY_APPLE_PAY_INTENT_ENDPOINT` defaults to `NO` in `project.yml`.
*   **Realtime**: Configurable via Info build settings in `project.yml`:
    `REALTIME_HOST`, `REALTIME_PORT`, `REALTIME_USE_TLS`, `REALTIME_APP_KEY`,
    `REALTIME_BROADCAST_AUTH_URL`, `REALTIME_PRIVATE_CHANNEL_TEMPLATE`, `REALTIME_EVENT_NAME`.
*   **Push Tokens Endpoint**: `PUSH_TOKENS_PATH` defaults to `/me/push-tokens` in `project.yml`.
    The app sends:
    * `POST {PUSH_TOKENS_PATH}` with body `{ token, platform: "ios", provider: "apns", environment, topic }`
    * `DELETE {PUSH_TOKENS_PATH}` with the same body to unregister on logout/disable.

## API Contract Check

Run this to verify the iOS endpoint surface is in sync with the latest Postman collection and that key pay-intent routing rules remain correct:

```bash
./scripts/check_postman_sync.sh /Users/jakhongirnematov/Downloads/Qarz-Qurs_All_Flows.postman_collection-2.json
```

## Project Structure

*   `App/`: Entry point (`QarzQursApp.swift`) and Global State.
*   `Core/`: Networking logic (`APIClient`) and utilities.
*   `Models/`: Data models (`User`, `Group`, `Expense`, `Debt`).
*   `Features/`: UI Views and ViewModels for Auth, Groups, Expenses, and Debts.

## Design Source of Truth

Figma file:
- [Qarz-Qurs iOS - Current UI + MVP Flows](https://www.figma.com/design/CF85InWV23pOtIaHM4EcRF)

Current lock package in repo:
- `docs/qarz-qurs-business-flows-v1.md`
- `docs/qarz-qurs-ia-page-map-v1.md`
- `docs/qarz-qurs-wireframe-checklist-v1.md`
- `docs/figma-handoff.md`
- `docs/figma-screen-inventory.csv`
- `output/figma/screenshots/20260304-181840/capture-manifest.csv`

Regenerate inventory/tokens and canonical baseline capture:

```bash
python3 scripts/generate_figma_inventory.py
python3 scripts/ensure_figma_inventory_states.py
python3 scripts/export_figma_tokens.py
python3 scripts/build_canonical_figma_capture.py --timestamp $(date +%Y%m%d-%H%M%S)
```
