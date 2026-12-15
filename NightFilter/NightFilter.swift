import AppIntents

/// Lives outside the app, so iOS can run the filter even when LOCK-IN is force-quit.
@main
struct NightFilter: AppIntentsExtension {}
