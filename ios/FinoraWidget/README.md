# Finora Widget (iOS)

Files in this folder are the WidgetKit source for the Finora home screen
widget. Xcode adds a widget extension as a separate target, so finish the
setup on a Mac:

1. Open `ios/Runner.xcworkspace` in Xcode.
2. Choose **File → New → Target… → Widget Extension**.
3. Name it `FinoraWidget`. Turn off **Include Configuration Intent**.
4. Replace the generated Swift file and `Info.plist` with the files here
   (`FinoraWidget.swift`, `Info.plist`).
5. Set the extension bundle ID to `com.example.keuangan.FinoraWidget`.
6. Add the **App Groups** capability to both `Runner` and `FinoraWidget`
   targets with the group `group.com.example.keuangan`. Use
   `FinoraWidget.entitlements` for the extension. The Runner target already
   points to `Runner/Runner.entitlements`.
7. Set the deployment target to iOS 15.0 or newer and build.

The Flutter app writes the summary to the App Group store through the
`keuangan/widget` channel in `ios/Runner/AppDelegate.swift`. Users add the
widget from the iOS widget gallery (long-press the home screen → **+** →
search **Finora**).
