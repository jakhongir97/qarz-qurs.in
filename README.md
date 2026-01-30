# Qarz-Qurs iOS App

This folder contains the source code and Xcode project for the Qarz-Qurs iOS Application.

## Getting Started

I have generated the Xcode project file for you. You do not need to create a project manually.

1.  **Open the Project**:
    *   Navigate to this folder (`WePayApp`) in Finder.
    *   Double-click **`WePay.xcodeproj`** to open it in Xcode.

2.  **Run the App**:
    *   In Xcode, select a Simulator (e.g., iPhone 15 or 16) from the top toolbar.
    *   Click the **Play** button (or press `Cmd + R`) to build and run.

## Configuration

*   **API URL**: The app is configured to connect to the live backend at `https://qarz-qurs.uz/api`.
*   You can change this in `Core/APIEndpoints.swift`.

## Project Structure

*   `App/`: Entry point (`WePayApp.swift`) and Global State.
*   `Core/`: Networking logic (`APIClient`) and utilities.
*   `Models/`: Data models (`User`, `Group`, `Expense`, `Debt`).
*   `Features/`: UI Views and ViewModels for Auth, Groups, Expenses, and Debts.
