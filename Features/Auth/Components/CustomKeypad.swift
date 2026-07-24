// Intentionally empty.
//
// The auth flow uses the system number pad so SMS AutoFill
// (textContentType(.oneTimeCode)) and QuickType keep working; a custom keypad
// would lose both. The unreferenced CustomKeypad/KeypadButtonStyle that shipped
// alongside it had no accessibility label on its delete key and animated its
// press unconditionally (ignoring Reduce Motion), so its contents were removed.
// The file itself stays because removing it from the project also requires an
// Xcode project change.
