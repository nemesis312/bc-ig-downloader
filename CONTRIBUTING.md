# Contributing

## Report a bug

Open a GitHub issue with the steps to reproduce, your macOS version, the output of `gallery-dl --version`, and the error shown in the app. Redact account information, private post links, local paths, and session data. Keep cookies files and downloaded media out of issues and pull requests.

## Make a change

1. Fork the repository and create a branch for the change.
2. Follow [Build and run](README.md#build-and-run) to build the app locally.
3. Verify the behavior you changed and run the relevant manual checks below.
4. Open a pull request with a short summary and the checks you ran. Include a screenshot for visible UI changes.

## Manual checks

- Launch the built app and confirm it opens to the link and destination controls.
- Paste a direct post link and a profile URL in separate attempts. The app should accept the post link and explain why it rejects the profile URL.
- Save a carousel you can access and check the numbered media and **Original post.webloc** shortcut.
- Save the same post to the same destination again and check for **Already saved**.
- Reopen the app and confirm that it remembers the destination. If your change touches sign-in, check retry behavior with a session you control.

Commit source changes and the icon assets where relevant. Keep generated app bundles, virtual environments, and build output local.
