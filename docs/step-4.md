# Deploy price ingestion

Run from the repository root in PowerShell with Supabase CLI v3 installed.
Replace the project reference with the value in your Supabase dashboard.
The existing root `.env` must contain one `METALS_DEV_API_KEY=...` entry.

```powershell
$projectRef = 'YOUR_PROJECT_REF'
supabase login
supabase link --project-ref $projectRef
supabase db push --remote --dry-run
supabase db push --remote
```

The dry run should list `20261226000100_metal_rates.sql` if it hasn't already
been applied. Confirm the target and migration list before pushing. The Edge
Function calls the RPC created by that migration.

Create a separate ignored file with only the two required secrets. The
following generates a dedicated ingestion token once and does not echo either
secret. To rotate the token later, update this file and upload it again.

```powershell
foreach ($secretFile in @('.env', '.env.ingestion')) {
    git check-ignore --quiet -- $secretFile
    if ($LASTEXITCODE -ne 0) { throw "$secretFile must be Git-ignored and untracked." }
}
if (-not (Test-Path -LiteralPath .env.ingestion)) {
    $keyLine = @(Get-Content -LiteralPath .env |
        Where-Object { $_ -match '^METALS_DEV_API_KEY=\S' })
    if ($keyLine.Count -ne 1) { throw 'Expected one METALS_DEV_API_KEY entry in .env.' }
    $bytes = [byte[]]::new(32)
    $random = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $random.GetBytes($bytes) } finally { $random.Dispose() }
    $token = ([BitConverter]::ToString($bytes)).Replace('-', '').ToLowerInvariant()
    @($keyLine[0], "PRICE_INGEST_TOKEN=$token") |
        Set-Content -Encoding ascii -LiteralPath .env.ingestion
    Remove-Variable keyLine, token, bytes
}
supabase secrets set --env-file .env.ingestion
supabase functions deploy sync-metal-prices --use-api
```

The function uses the project URL and server-side database credential which
Supabase injects. Its config disables the gateway JWT check so the handler
can authenticate the dedicated token from `Authorization: Bearer …`. The
function rejects public keys, user JWTs and invalid tokens before contacting
metals.dev. Keep the ingestion token server-side.

## Test without spending API quota

```powershell
node --test supabase/functions/sync-metal-prices/handler.test.ts
cd app
flutter test --reporter expanded
```

Use Node 24 or later for the TypeScript test file. The Edge Function tests
mock both metals.dev and Supabase. One authenticated invocation makes one
`/latest` request and, after validation, one write RPC call. If any selected
quote is invalid or missing, the function writes nothing. Step 4 does not
install a schedule.

The provider timestamp identifies the feed observation for deduplication. It
does not establish the fixing publication time. `fetched_at` records the
successful check associated with the stored observation, and the success
response returns the invocation's `last_checked_at`. Quote-specific
`source_updated_at` stays null.
