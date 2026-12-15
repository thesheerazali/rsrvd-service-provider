# Firebase options (per environment)

**Staging project:** `rsrvd-1ea30` — `firebase_options_staging.dart` is generated.

```bash
# Re-run staging if needed
flutterfire configure --project=rsrvd-1ea30 \
  --platforms=android,ios \
  --out=lib/core/config/firebase/firebase_options_staging.dart

# Prod (when second project exists)
flutterfire configure --project=<PROD_PROJECT_ID> \
  --platforms=android,ios \
  --out=lib/core/config/firebase/firebase_options_prod.dart
```

Staging launch configs use `FIREBASE_CONFIGURED=true`.
Prod stays `false` until prod options exist.

These generated files (`firebase_options*.dart`, `google-services.json`,
`GoogleService-Info.plist`) are gitignored — keep them local / share via
secure channel, not git.
