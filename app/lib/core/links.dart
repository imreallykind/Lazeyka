/// Optional link to get a subscription (compile-time override via `--dart-define=BOT_URL=...`).
/// Empty by default for the standalone client: the button is not shown.
const botUrl = String.fromEnvironment('BOT_URL');
